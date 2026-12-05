package main

import (
	"bytes"
	"io"
	"io/fs"

	"github.com/hajimehoshi/ebiten/v2/audio"
	"github.com/hajimehoshi/ebiten/v2/audio/wav"
)

const sampleRate = 44100

type Sound struct {
	ctx   *audio.Context
	sfx   map[string][]byte
	bgm   *audio.Player
	amb   *audio.Player
	Muted bool
	last  map[string]int // 同じ音の鳴らしすぎ防止(ティック)
	tick  int
}

var Snd *Sound

func decodeWav(path string) []byte {
	b, err := fs.ReadFile(assetFS, path)
	if err != nil {
		return nil
	}
	st, err := wav.DecodeWithSampleRate(sampleRate, bytes.NewReader(b))
	if err != nil {
		return nil
	}
	pcm, err := io.ReadAll(st)
	if err != nil {
		return nil
	}
	return pcm
}

func loopPlayer(ctx *audio.Context, path string, vol float64) *audio.Player {
	pcm := decodeWav(path)
	if pcm == nil {
		return nil
	}
	l := audio.NewInfiniteLoop(bytes.NewReader(pcm), int64(len(pcm)))
	p, err := ctx.NewPlayer(l)
	if err != nil {
		return nil
	}
	p.SetVolume(vol)
	return p
}

func initSound(muted bool) {
	s := &Sound{ctx: audio.NewContext(sampleRate), sfx: map[string][]byte{}, last: map[string]int{}, Muted: muted}
	for _, n := range []string{"coin", "register", "build", "sell", "click", "error", "win", "lose", "chime", "fanfare", "angry"} {
		if pcm := decodeWav("assets/sfx/" + n + ".wav"); pcm != nil {
			s.sfx[n] = pcm
		}
	}
	s.bgm = loopPlayer(s.ctx, "assets/bgm/day.wav", 0.55)
	s.amb = loopPlayer(s.ctx, "assets/bgm/ambience.wav", 0.8)
	Snd = s
	s.applyMute()
}

func (s *Sound) applyMute() {
	for _, p := range []*audio.Player{s.bgm, s.amb} {
		if p == nil {
			continue
		}
		if s.Muted {
			p.Pause()
		} else {
			p.Play()
		}
	}
}

func (s *Sound) Toggle() {
	s.Muted = !s.Muted
	s.applyMute()
}

func (s *Sound) Tick() { s.tick++ }

// 同じ音は gap ティック空ける
func (s *Sound) Play(name string, vol float64, gap int) {
	if s == nil || s.Muted {
		return
	}
	if t, ok := s.last[name]; ok && s.tick-t < gap {
		return
	}
	pcm := s.sfx[name]
	if pcm == nil {
		return
	}
	s.last[name] = s.tick
	p := s.ctx.NewPlayerFromBytes(pcm)
	p.SetVolume(vol)
	p.Play()
}
