package main

import (
	"encoding/json"
)

// 保存する形(客は保存しない。閉店後=次の日の朝から再開)
type SaveMachine struct {
	Genre               Genre
	Title               string
	Appeal              float64
	X, Y                int
	Flip                bool
	Price, Bought, Cost int
	Prize               int
	Rate                float64
	PlaysAll, RevAll    int
}

type SaveStore struct {
	Loc, W, H    int
	Floor        [][]uint8
	WallL, WallR []uint8
	Rep          float64
	Machines     []SaveMachine
}

type SaveData struct {
	Version int
	Money   int
	DayN    int
	Titles  [GenreCount]Title
	NextRel int
	NextID  int
	Cur     int
	Stores  []SaveStore
	History []DayReport
}

func (w *World) Marshal() ([]byte, error) {
	sd := SaveData{Version: 1, Money: w.Money, DayN: w.DayN, Titles: w.Titles, NextRel: w.NextRel, NextID: w.nextID, Cur: w.Cur}
	h := w.History
	if len(h) > 60 {
		h = h[len(h)-60:]
	}
	sd.History = h
	for _, s := range w.Stores {
		ss := SaveStore{Loc: s.Loc, W: s.W, H: s.H, Floor: s.Floor, WallL: s.WallL, WallR: s.WallR, Rep: s.Rep}
		for _, m := range s.Machines {
			ss.Machines = append(ss.Machines, SaveMachine{m.Genre, m.Title, m.Appeal, m.X, m.Y, m.Flip, m.Price, m.Bought, m.Cost, m.Prize, m.Rate, m.PlaysAll, m.RevAll})
		}
		sd.Stores = append(sd.Stores, ss)
	}
	return json.Marshal(sd)
}

// 読み込んだら「その日の朝」から始める
func Unmarshal(b []byte) (*World, error) {
	var sd SaveData
	if err := json.Unmarshal(b, &sd); err != nil {
		return nil, err
	}
	w := &World{Money: sd.Money, DayN: sd.DayN, Titles: sd.Titles, NextRel: sd.NextRel, nextID: sd.NextID, Cur: sd.Cur, History: sd.History, Minute: OpenMinute}
	for _, ss := range sd.Stores {
		s := &Store{Loc: ss.Loc, Rep: ss.Rep, Floor: ss.Floor, WallL: ss.WallL, WallR: ss.WallR}
		s.Resize(ss.W, ss.H)
		s.Day.Voices = map[string]int{}
		for _, sm := range ss.Machines {
			m := &Machine{ID: 0, Genre: sm.Genre, Title: sm.Title, Appeal: sm.Appeal, X: sm.X, Y: sm.Y, Flip: sm.Flip,
				Price: sm.Price, Bought: sm.Bought, Cost: sm.Cost, Prize: sm.Prize, Rate: sm.Rate, PlaysAll: sm.PlaysAll, RevAll: sm.RevAll}
			w.nextID++
			m.ID = w.nextID
			s.Place(m)
		}
		w.Stores = append(w.Stores, s)
		w.Spawn = append(w.Spawn, 0)
	}
	if len(w.Stores) == 0 {
		return nil, errNoStore
	}
	w.Cur = clampi(w.Cur, 0, len(w.Stores)-1)
	return w, nil
}

type saveErr string

func (e saveErr) Error() string { return string(e) }

const errNoStore = saveErr("店がない")
