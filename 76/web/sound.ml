(* 打鍵音。asset1204 の効果音 3つ(ui_type・ui_error・ui_toggle)を public/sfx/ にコピーして使う。既定は消音。
   Web Audio で鳴らす(速く打っても遅れず、前の音を切らない)。読み込みは http で配信したときだけ。
   音の大きさ・高さのゆらぎは下の JS(gain / playbackRate)で決める。 *)

open Js_of_ocaml
open Ui

let storage_key = "golf76:sound"
let on = ref (ls_get storage_key = Some "1")
let names = [ "ui_type"; "ui_error"; "ui_toggle" ]

(* 名前ごとに1回だけ読み込んで(decodeAudioData)、鳴らすたびに新しい再生ノードを作る。
   まだ読み込み中の音は、読み終わったら1回だけ鳴らす。速さを ±5% ゆらして、同じ音の連打が機械的にならないようにする *)
let engine : Js.Unsafe.any =
  Js.Unsafe.js_expr
    {js|(function(){
  var ctx=null,bufs={},busy={},after={};
  function ac(){if(!ctx){var C=window.AudioContext||window.webkitAudioContext;if(C)ctx=new C();}return ctx;}
  function go(n,v){var c=ac(),b=bufs[n];if(!c||!b)return;if(c.state==='suspended')c.resume();
    var s=c.createBufferSource(),g=c.createGain();s.buffer=b;s.playbackRate.value=0.95+Math.random()*0.1;g.gain.value=v;
    s.connect(g);g.connect(c.destination);s.start(0);}
  function load(n){var c=ac();if(!c||bufs[n]||busy[n])return;busy[n]=1;
    fetch('sfx/'+n+'.wav').then(function(r){return r.arrayBuffer();}).then(function(b){return c.decodeAudioData(b);})
    .then(function(d){bufs[n]=d;if(after[n]!==undefined){var v=after[n];delete after[n];go(n,v);}})
    .catch(function(){busy[n]=0;});}
  return {load:load,play:function(n,v){if(bufs[n]){go(n,v);}else{after[n]=v;load(n);}}};
})()|js}

let preload () = List.iter (fun n -> ignore (Js.Unsafe.meth_call engine "load" [| Js.Unsafe.inject (Js.string n) |])) names

let play ?(vol = 0.8) name =
  if !on then ignore (Js.Unsafe.meth_call engine "play" [| Js.Unsafe.inject (Js.string name); Js.Unsafe.inject vol |])

let render () =
  let b = by_id "sound" in
  set_html b (if !on then "♪ 打鍵音 オン" else "♪ 打鍵音 オフ");
  b##setAttribute (Js.string "aria-pressed") (Js.string (if !on then "true" else "false"))

let init () =
  if !on then preload ();
  render ();
  (by_id "sound")##.onclick :=
    Dom_html.handler (fun _ ->
        on := not !on;
        ls_set storage_key (if !on then "1" else "0");
        if !on then (preload (); play "ui_toggle");
        render ();
        (* フォーカスを残すと、Enter や Space が打鍵のつもりで切り替えてしまう *)
        (by_id "sound")##blur;
        Js._false)
