//go:build js

package main

import (
	"net/url"
	"strconv"
	"syscall/js"
)

const lsKey = "arcade61_save"

func writeSave(b []byte) error {
	js.Global().Get("localStorage").Call("setItem", lsKey, string(b))
	return nil
}

func readSave() ([]byte, error) {
	v := js.Global().Get("localStorage").Call("getItem", lsKey)
	if v.IsNull() || v.IsUndefined() {
		return nil, errNoStore
	}
	return []byte(v.String()), nil
}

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

// ブラウザでは ?demo=10&at=18&sel&report&build=3&zoom=2&mute
func parseOpts() Opts {
	o := Opts{Build: -1, Zoom: 1}
	q, _ := url.ParseQuery(js.Global().Get("location").Get("search").String()[min(1, len(js.Global().Get("location").Get("search").String())):])
	num := func(k string, def int) int {
		if v, err := strconv.Atoi(q.Get(k)); err == nil {
			return v
		}
		return def
	}
	o.Demo = num("demo", 0)
	o.At = num("at", 0)
	o.Build = num("build", -1)
	o.Zoom = num("zoom", 1)
	_, o.Mute = q["mute"]
	_, o.New = q["new"]
	_, o.Sel = q["sel"]
	_, o.Report = q["report"]
	_, o.Stats = q["stats"]
	_, o.Heat = q["heat"]
	if o.Demo > 0 {
		o.Mute = true
	}
	return o
}
