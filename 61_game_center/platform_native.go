//go:build !js

package main

import (
	"flag"
	"os"
	"path/filepath"
)

func savePath() string {
	d, err := os.UserConfigDir()
	if err != nil {
		d = "."
	}
	return filepath.Join(d, "arcade61", "save.json")
}

func writeSave(b []byte) error {
	p := savePath()
	if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
		return err
	}
	return os.WriteFile(p, b, 0o644)
}

func readSave() ([]byte, error) { return os.ReadFile(savePath()) }

type Opts struct {
	Sim    int
	Demo   int
	At     int
	Mute   bool
	New    bool
	Sel    bool
	Report bool
	Build  int
	Zoom   int
	Shot   string
	Stats  bool
	Heat   bool
}

func parseOpts() Opts {
	var o Opts
	flag.IntVar(&o.Sim, "sim", 0, "画面なしで N 日回して数字を出す")
	flag.IntVar(&o.Demo, "demo", 0, "自動で N 日進めた店から始める")
	flag.IntVar(&o.At, "at", 0, "その日の何時から始めるか(例 18)")
	flag.BoolVar(&o.Mute, "mute", false, "音を消して始める")
	flag.BoolVar(&o.New, "new", false, "保存を読まずに始める")
	flag.BoolVar(&o.Sel, "sel", false, "台を1つ選んだ状態で始める")
	flag.BoolVar(&o.Report, "report", false, "日報を出した状態で始める")
	flag.IntVar(&o.Build, "build", -1, "建てるメニューを選んだ状態で始める(ジャンル番号)")
	flag.IntVar(&o.Zoom, "zoom", 1, "拡大(1 か 2)")
	flag.StringVar(&o.Shot, "shot", "", "最初の画面を PNG に保存して終わる")
	flag.BoolVar(&o.Stats, "stats", false, "客層の分析を出して始める")
	flag.BoolVar(&o.Heat, "heat", false, "客の通り道を出して始める")
	flag.Parse()
	return o
}
