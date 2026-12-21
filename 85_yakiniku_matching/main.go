package main

import (
	"context"
	"embed"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"sync"
	"time"

	"github.com/coder/websocket"
)

//go:embed web
var webFS embed.FS

type Server struct {
	mu      sync.Mutex
	rooms   map[string]*Room
	perIP   map[string][]time.Time
	develop bool
	lanURL  string // --lan のときだけ。ロビーに「他の人が開く URL」として出す
	devkit  string
}

func (s *Server) get(code string) *Room {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.rooms[code]
}

func clientIP(r *http.Request) string {
	h, _, _ := net.SplitHostPort(r.RemoteAddr)
	// --tunnel(cloudflared)経由は全員が 127.0.0.1 から来るので、本当の送信元を見る(手元のプロセスからのときだけ信じる)
	if ip := net.ParseIP(h); ip != nil && ip.IsLoopback() {
		if f := r.Header.Get("Cf-Connecting-Ip"); f != "" {
			return f
		}
	}
	return h
}

func (s *Server) createRoom(w http.ResponseWriter, r *http.Request) {
	var body struct{ Key string }
	if err := json.NewDecoder(io.LimitReader(r.Body, 512)).Decode(&body); err != nil || !validKey(body.Key) {
		http.Error(w, "bad request", 400)
		return
	}
	s.mu.Lock()
	ip := clientIP(r)
	now := time.Now()
	recent := s.perIP[ip][:0]
	for _, t := range s.perIP[ip] {
		if now.Sub(t) < time.Minute {
			recent = append(recent, t)
		}
	}
	if len(recent) >= RoomsPerMin {
		s.perIP[ip] = recent
		s.mu.Unlock()
		http.Error(w, "部屋を作りすぎです。少し待ってください", 429)
		return
	}
	s.perIP[ip] = append(recent, now)
	var code string
	for {
		code = newCode()
		if s.rooms[code] == nil {
			break
		}
	}
	s.rooms[code] = &Room{Code: code, Phase: "lobby", HostKey: body.Key, Last: now}
	s.mu.Unlock()
	json.NewEncoder(w).Encode(map[string]string{"code": code})
}

func (s *Server) ws(w http.ResponseWriter, r *http.Request) {
	room := s.get(strings.ToUpper(r.PathValue("code")))
	key, name := r.URL.Query().Get("key"), cleanName(r.URL.Query().Get("name"))
	if room == nil || !validKey(key) || name == "" {
		http.Error(w, "not found", 404)
		return
	}
	c, err := websocket.Accept(w, r, nil)
	if err != nil {
		return
	}
	defer c.CloseNow()
	c.SetReadLimit(2048)
	ctx, cancel := context.WithCancel(r.Context())
	defer cancel()
	cn := &Conn{send: make(chan []byte, 8)}
	cn.close = func(reason string) { c.Close(websocket.StatusPolicyViolation, reason); cancel() }
	m, why := room.join(key, name, cn)
	if m == nil {
		c.Close(websocket.StatusPolicyViolation, why)
		return
	}
	defer room.leave(m, cn)
	go func() {
		for {
			select {
			case b := <-cn.send:
				if c.Write(ctx, websocket.MessageText, b) != nil {
					cancel()
					return
				}
			case <-ctx.Done():
				return
			}
		}
	}()
	winStart, n := time.Now(), 0
	for {
		_, data, err := c.Read(ctx)
		if err != nil {
			return
		}
		if time.Since(winStart) > time.Second {
			winStart, n = time.Now(), 0
		}
		if n++; n > MsgsPerSec {
			c.Close(websocket.StatusPolicyViolation, "送りすぎです")
			return
		}
		var msg Msg
		if json.Unmarshal(data, &msg) == nil {
			room.handle(m, msg)
		}
	}
}

// 使い終わった部屋を消す(最後の操作から RoomIdleTTL 秒)
func (s *Server) janitor() {
	for range time.Tick(time.Minute) {
		s.mu.Lock()
		for code, r := range s.rooms {
			r.mu.Lock()
			if time.Since(r.Last) > RoomIdleTTL*time.Second {
				delete(s.rooms, code)
			}
			r.mu.Unlock()
		}
		s.mu.Unlock()
	}
}

// ボットを動かす(各部屋を BotTickMs ごとに見る)
func (s *Server) botLoop() {
	for range time.Tick(BotTickMs * time.Millisecond) {
		s.mu.Lock()
		rooms := make([]*Room, 0, len(s.rooms))
		for _, r := range s.rooms {
			rooms = append(rooms, r)
		}
		s.mu.Unlock()
		for _, r := range rooms {
			r.botTick()
			r.serveTick()
		}
	}
}

var idRe = regexp.MustCompile(`^[A-Za-z0-9_-]{1,80}$`)

func (s *Server) routes() http.Handler {
	mux := http.NewServeMux()
	sub, _ := fs.Sub(webFS, "web")
	index, _ := fs.ReadFile(sub, "index.html")
	if s.develop { // 開発モード: dev.js を差し込み、記録の保存・取得を受ける
		tag := `<script src="/devkit/dev.js" data-app="85" data-save="/devkit/save" data-log="/devkit/log/"></script></head>`
		index = []byte(strings.Replace(string(index), "</head>", tag, 1))
		mux.HandleFunc("GET /devkit/dev.js", func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "text/javascript; charset=utf-8")
			b, _ := os.ReadFile(filepath.Join(s.devkit, "dev.js"))
			w.Write(b)
		})
		mux.HandleFunc("POST /devkit/save", func(w http.ResponseWriter, r *http.Request) {
			b, _ := io.ReadAll(io.LimitReader(r.Body, 20<<20))
			var h struct {
				ID string `json:"id"`
			}
			if json.Unmarshal(b, &h) != nil || !idRe.MatchString(h.ID) {
				http.Error(w, "bad id", 400)
				return
			}
			os.MkdirAll("feedback", 0o755)
			os.WriteFile(filepath.Join("feedback", h.ID+".json"), b, 0o644)
			w.Write([]byte("ok"))
		})
		mux.HandleFunc("GET /devkit/log/{id}", func(w http.ResponseWriter, r *http.Request) {
			id := r.PathValue("id")
			if !idRe.MatchString(id) {
				http.NotFound(w, r)
				return
			}
			b, err := os.ReadFile(filepath.Join("feedback", id+".json"))
			if err != nil {
				http.NotFound(w, r)
				return
			}
			w.Header().Set("Content-Type", "application/json")
			w.Write(b)
		})
	}
	mux.HandleFunc("GET /{$}", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Cache-Control", "no-store")
		w.Write(index)
	})
	mux.Handle("GET /", http.FileServer(http.FS(sub)))
	mux.HandleFunc("GET /api/info", func(w http.ResponseWriter, r *http.Request) {
		json.NewEncoder(w).Encode(map[string]string{"lan": s.lanURL})
	})
	mux.HandleFunc("GET /api/items", func(w http.ResponseWriter, r *http.Request) { json.NewEncoder(w).Encode(Items) })
	mux.HandleFunc("POST /api/rooms", s.createRoom)
	mux.HandleFunc("GET /ws/{code}", s.ws)
	return mux
}

func lanIP() string {
	addrs, _ := net.InterfaceAddrs()
	for _, a := range addrs {
		if n, ok := a.(*net.IPNet); ok && !n.IP.IsLoopback() && n.IP.To4() != nil {
			return n.IP.String()
		}
	}
	return ""
}

func main() {
	port := flag.Int("port", 8085, "ポート")
	lan := flag.Bool("lan", false, "同じ Wi-Fi の端末からも入れるようにする(既定は自分のPCだけ)")
	develop := flag.Bool("develop", false, "開発モード(操作の記録・メモ欄)")
	open := flag.Bool("open", false, "起動したらブラウザで開く")
	devkit := flag.String("devkit", "../_devkit", "_devkit のある場所")
	flag.Parse()

	s := &Server{rooms: map[string]*Room{}, perIP: map[string][]time.Time{}, develop: *develop, devkit: *devkit}
	go s.janitor()
	go s.botLoop()
	host := "127.0.0.1"
	if *lan {
		host = "0.0.0.0"
	}
	ln, err := net.Listen("tcp", fmt.Sprintf("%s:%d", host, *port))
	if err != nil {
		fmt.Fprintln(os.Stderr, "起動できません:", err)
		os.Exit(1)
	}
	url := fmt.Sprintf("http://localhost:%d", *port)
	fmt.Println("🥩 焼肉マッチング 起動")
	fmt.Println("  ホスト:", url)
	if *lan {
		if ip := lanIP(); ip != "" {
			s.lanURL = fmt.Sprintf("http://%s:%d", ip, *port)
			fmt.Println("  同じ Wi-Fi の人:", s.lanURL)
		}
	}
	if *develop {
		fmt.Println("  開発モード: 操作の記録は feedback/ に保存")
	}
	if *open {
		exec.Command("open", url).Start()
	}
	if err := http.Serve(ln, s.routes()); err != nil {
		fmt.Fprintln(os.Stderr, err)
	}
}
