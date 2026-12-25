# world_ground(gen: tools/gen_world_ground.py。実行は tools で `uv run --no-project --with pillow --with numpy gen_world_ground.py`)
共通: 夜の野営地。物は黒い輪郭 0 を 1px+影 1 段、地面は輪郭なし。足元は下から 3 マス上(world.meta.json の foot_y は上から数えた y)。足元に紺(1)の接地影つき。
- ground_grass_1/2/3 16×16: 草(i・j、k は 0〜2 点)。縦横とも回り込みで継ぎ目なし。3 種を混ぜて敷く。
- ground_dirt 16×16: 踏み固めた土(焚き火のまわり用)。小石は 1 つだけ(多いと敷いたとき格子が見える)。
- ground_path 16×16: **横向き**の踏み跡(左右はつながる。上下の端は草)。縦に使うなら 90°回す。
- ground_flower / ground_mushroom 16×16: 草に花 / きのこ。敷き詰めると目立つので、まばらに(全体の 1 割以下)。
- tree_a 32×48 針葉樹 / tree_b 32×48 広葉樹(実の赤い点つき) / tree_dead 32×44 枯れ木: 当たりは幹の根元の円だけ(collide)。木は足元 y で前後を並べる。
- stump 16×12 / bush 20×14(茂み。赤い実) / rock_s 12×10 / rock_l 24×18(苔つき)。
- campbase_unlit 32×20: 石の輪+立てかけた薪 2 本+横たえた 1 本。上に fx/fire/campfire(40×40、底の中央 (20,36))を、台の (16,12) に底中央を合わせて重ねる。
- campbase_embers 32×20: 黒く焦げた薪+赤い熾火の点。fx/fire/ember_rise を (16,9) あたりに。
- torchpost 8×24: 杭+先の巻き布。fx/fire/torch(24×40、底の中央 (12,39))を、杭の (4,6) に底中央を合わせて重ねる。
- tent 48×40: 青い 2 人用テント。入口は正面(中央 x=24、足元 y=37)、てっぺんに赤い旗。collide は円 3 つ。
- world.meta.json に全部の w h foot_y と collide(円)・anchor(fx の重ね位置)。確認用: _sheet_world_ground.png(物の一覧)と _sheet_world_ground_tiles.png(タイルを敷いたもの。上 6 行は混ぜ敷き、下 4 行は草だけ)。
