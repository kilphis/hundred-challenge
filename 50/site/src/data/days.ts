// 日ごとのデータ。生成元は days.generated.json(`node tools/gen_days.mjs`)。文言を直すときは OVERRIDES だけ触る。
import raw from "./days.generated.json";

export type Day = { n: number; okimochi: string; dir: string; title: string; tech: string; thumb: string | null; video: string | null; url: string | null; run: string | null };

// 自己紹介(B)。名前・肩書・リンクはここで直す。
export const PROFILE = {
  name: "KilphisChocolate",
  role: "毎日ひとつ、ちがう技術で作る",
  text: "毎日ひとつ、ちがう技術でものを作っています。ゲーム、3D、シミュレーション、道具。100日のうち50日が過ぎました。ここに並べたのは、その途中経過です。作品にカーソルを合わせると、作ったときの気持ちが読めます。",
  // href が空のものは「準備中」表示になる。URL が決まったらここに書く。
  links: [
    { label: "NOTE", href: "https://note.com/kilphis" },
    { label: "ZENN", href: "https://zenn.dev/kilphy" },
    { label: "BLUESKY", href: "https://bsky.app/profile/kilphischocolate.bsky.social" },
    { label: "GITHUB", href: "https://github.com/kilphis/hundred-challenge" },
  ],
};

// 大きく見せる作品(B)。表示のたびにスクショのある日からランダムに4つ選ぶ。これは JS が無いときの初期表示。
export const FEATURED = [46, 41, 44, 47];

// 文言の手直し。{ 日番号: { title?, tech? } }
export const OVERRIDES: Record<number, Partial<Pick<Day, "title" | "tech">>> = {};

const seen = new Map<number, Day>();
for (const d of raw as Day[]) {
  if (d.n === 50 || !d.title) continue;
  const prev = seen.get(d.n);
  // okimochi は数字だけのフォルダ側にしか無い日がある(43・44)ので、空なら相手から借りる
  if (!prev || d.dir.length > prev.dir.length) seen.set(d.n, { ...d, okimochi: d.okimochi || prev?.okimochi || "", ...OVERRIDES[d.n] });
  else if (!prev.okimochi) prev.okimochi = d.okimochi;
}
export const DAYS: Day[] = [...seen.values()].sort((a, b) => a.n - b.n);
export const byN = (n: number) => DAYS.find(d => d.n === n)!;
export const dayHref = (d: Day, base: string) => d.url ?? `${base}days/${d.n}/`;
export const GITHUB_TREE = "https://github.com/kilphis/hundred-challenge/tree/main/";
