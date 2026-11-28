// 脚ごとの形(0〜5 番 = 付け根の角度 30°+60°×番号)。E キーの手直しパネルの「legs.js に保存」がこのファイルを書き直す。
// femur / tibia = 骨のしなり [u, a](意味は defs.js の legPresets)。vein = 脈の付き方(つまみは defs.js の veinSliders)。thick = 節の間ごとの太さ(1 = 元の太さ)
window.LEG_SHAPES = [
  {"femur":[[0.5,0.13]],"tibia":[[0.36,0.08]],"vein":{"trunks":8,"depth":2,"split":0.5,"start":0.18,"gap":0.26,"spread":0.3,"wave":1,"twist":0.33,"width":1,"shrink":0.3,"height":1,"glow":0.8,"fromFoot":false,"seed":77}},
  {"femur":[[0.28,0.08],[0.72,-0.07]],"tibia":[[0.25,0.06],[0.68,-0.045]],"vein":{"trunks":8,"depth":2,"split":0.5,"start":0.18,"gap":0.26,"spread":0.3,"wave":1,"twist":0.33,"width":1,"shrink":0.3,"height":1,"glow":0.8,"fromFoot":false,"seed":78}},
  {"femur":[[0.5,0.13]],"tibia":[[0.36,0.08]],"vein":{"trunks":4,"depth":3,"split":0.85,"start":0.08,"gap":0.2,"spread":0.42,"wave":0.6,"twist":0.15,"width":1.6,"shrink":0.55,"height":1.3,"glow":0.6,"fromFoot":false,"seed":12}},
  {"femur":[[0.28,0.08],[0.72,-0.07]],"tibia":[[0.25,0.06],[0.68,-0.045]],"vein":{"trunks":4,"depth":3,"split":0.85,"start":0.08,"gap":0.2,"spread":0.42,"wave":0.6,"twist":0.15,"width":1.6,"shrink":0.55,"height":1.3,"glow":0.6,"fromFoot":true,"seed":13}},
  {"femur":[[0.28,-0.08],[0.72,0.07]],"tibia":[[0.25,-0.06],[0.68,0.045]],"vein":{"trunks":5,"depth":1,"split":0.5,"start":0.18,"gap":0.26,"spread":0.3,"wave":1,"twist":1.2,"width":1.3,"shrink":0.3,"height":1,"glow":0.8,"fromFoot":false,"seed":40}},
  {"femur":[[0.4,0.1]],"tibia":[[0.55,0.1]],"vein":{"trunks":6,"depth":2,"split":1,"start":0.12,"gap":0.22,"spread":0.36,"wave":1.4,"twist":0.2,"width":1.3,"shrink":0.5,"height":1.2,"glow":0.6,"fromFoot":false,"seed":31}}
];
