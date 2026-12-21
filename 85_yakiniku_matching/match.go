package main

import "sort"

// 票の印。love=◎ ok=○ ng=×
type Ballot struct {
	Name  string
	Marks map[string]string
}

type Row struct {
	Item      string   `json:"item"`
	Love      int      `json:"love"`
	Okay      int      `json:"okay"`
	Ng        int      `json:"ng"`
	NgNames   []string `json:"ngNames"`
	LoveNames []string `json:"loveNames"` // ◎の人
	OkNames   []string `json:"okNames"`   // ○の人
}

type Result struct {
	Picks    []Row `json:"picks"`    // ×が誰もいない品を順位順に。先頭 PickN 件に「注文」の印
	Excluded []Row `json:"excluded"` // ×が1人でもいる品(定義順)。NgNames に誰が×かを入れる
}

// Match は全員の票から注文を決める純関数。
// ×が1人でもいる品は除外し、◎の数→○の数→品目の並び順で並べる。
func Match(items []Item, ballots []Ballot) Result {
	picks := []Row{}
	excl := []Row{}
	for _, it := range items {
		r := Row{Item: it.ID, NgNames: []string{}, LoveNames: []string{}, OkNames: []string{}}
		for _, b := range ballots {
			switch b.Marks[it.ID] {
			case "love":
				r.Love++
				r.LoveNames = append(r.LoveNames, b.Name)
			case "ok":
				r.Okay++
				r.OkNames = append(r.OkNames, b.Name)
			case "ng":
				r.Ng++
				r.NgNames = append(r.NgNames, b.Name)
			}
		}
		switch {
		case r.Ng > 0:
			excl = append(excl, r)
		case r.Love+r.Okay > 0: // だれも触れていない品は出さない
			picks = append(picks, r)
		}
	}
	sort.SliceStable(picks, func(i, j int) bool {
		if picks[i].Love != picks[j].Love {
			return picks[i].Love > picks[j].Love
		}
		return picks[i].Okay > picks[j].Okay
	})
	return Result{Picks: picks, Excluded: excl}
}
