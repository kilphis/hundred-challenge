package main

import "testing"

func b(name string, m map[string]string) Ballot { return Ballot{name, m} }

func TestMatchExcludesNg(t *testing.T) {
	r := Match(Items, []Ballot{
		b("a", map[string]string{"karubi": "love", "hormone": "ng", "tanshio": "ok"}),
		b("b", map[string]string{"karubi": "ok", "hormone": "love", "tanshio": "love"}),
	})
	if len(r.Picks) != 2 || r.Picks[0].Item != "tanshio" {
		t.Fatalf("◎1○1 同士は定義順(tanshio が先): %v", r.Picks)
	}
	if len(r.Excluded) != 1 || r.Excluded[0].Item != "hormone" || r.Excluded[0].NgNames[0] != "a" {
		t.Fatalf("excluded=%v", r.Excluded)
	}
}

func TestMatchEmpty(t *testing.T) {
	r := Match(Items, nil)
	if r.Picks == nil || r.Excluded == nil || len(r.Picks) != 0 || len(r.Excluded) != 0 {
		t.Fatal("空でも [] を返す")
	}
}

func TestMatchRankAndTwoNg(t *testing.T) {
	r := Match(Items, []Ballot{
		b("a", map[string]string{"mino": "ng", "rice": "ok", "rosu": "love"}),
		b("b", map[string]string{"mino": "ng", "rice": "love", "rosu": "love"}),
		b("c", map[string]string{"mino": "love"}),
	})
	if len(r.Excluded) != 1 || len(r.Excluded[0].NgNames) != 2 {
		t.Fatalf("excluded=%+v", r.Excluded)
	}
	if len(r.Picks) != 2 || r.Picks[0].Item != "rosu" || r.Picks[1].Item != "rice" {
		t.Fatalf("picks=%+v", r.Picks)
	}
}
