// 登場する会社のバランスシート。すべて架空。
// sec: ca 流動資産 / fa 固定資産 / cl 流動負債 / fl 固定負債 / eq 純資産
// 左(ca+fa)と右(cl+fl+eq)の合計は必ず一致させること(起動時に checkBalance で確かめる)。
// flows は「1年のお金の動き」(任意)。v は入ってくるお金が +、出ていくお金が −。

export const COMPANIES = {
  komugi: {
    name: 'パン屋 こむぎ堂',
    unit: '万円',
    note: '駅前で10年続く小さなパン屋。',
    items: [
      { id: 'cash', sec: 'ca', label: '現金・預金', v: 400 },
      { id: 'ar', sec: 'ca', label: '売掛金(カフェへの卸の代金)', v: 100 },
      { id: 'stock', sec: 'ca', label: '在庫(小麦・バター)', v: 50 },
      { id: 'oven', sec: 'fa', label: 'オーブン・設備', v: 800 },
      { id: 'interior', sec: 'fa', label: '店の内装', v: 250 },
      { id: 'ap', sec: 'cl', label: '買掛金(小麦の代金)', v: 80 },
      { id: 'loan_s', sec: 'cl', label: '1年以内に返す借入金', v: 120 },
      { id: 'loan_l', sec: 'fl', label: '銀行からの長期借入金', v: 600 },
      { id: 'capital', sec: 'eq', label: '資本金(店主が出したお金)', v: 500 },
      { id: 'retained', sec: 'eq', label: '利益剰余金(これまでの利益の積み上げ)', v: 300 },
    ],
  },

  yamabiko: {
    name: 'やまびこベーカリー',
    unit: '万円',
    note: 'こむぎ堂と同じ大きさのパン屋。設備は豪華。',
    items: [
      { id: 'cash', sec: 'ca', label: '現金・預金', v: 150 },
      { id: 'ar', sec: 'ca', label: '売掛金', v: 100 },
      { id: 'stock', sec: 'ca', label: '在庫', v: 50 },
      { id: 'oven', sec: 'fa', label: 'オーブン・設備', v: 1000 },
      { id: 'interior', sec: 'fa', label: '店の内装', v: 300 },
      { id: 'ap', sec: 'cl', label: '買掛金', v: 120 },
      { id: 'loan_s', sec: 'cl', label: '1年以内に返す借入金', v: 380 },
      { id: 'loan_l', sec: 'fl', label: '銀行からの長期借入金', v: 940 },
      { id: 'capital', sec: 'eq', label: '資本金', v: 300 },
      { id: 'retained', sec: 'eq', label: '利益剰余金(マイナス)', v: -140 },
    ],
  },

  aoba: {
    name: 'あおば商事',
    unit: '万円',
    note: '雑貨の卸売。社長は別に会社をいくつか持っている。',
    items: [
      { id: 'cash', sec: 'ca', label: '現金・預金', v: 200 },
      { id: 'ar', sec: 'ca', label: '売掛金', v: 300 },
      { id: 'loan_rel', sec: 'ca', label: '関係会社への短期貸付金', v: 2500 },
      { id: 'recv_rel', sec: 'ca', label: '関係会社への未収入金', v: 400 },
      { id: 'bldg', sec: 'fa', label: '倉庫(建物)', v: 600 },
      { id: 'ap', sec: 'cl', label: '買掛金', v: 300 },
      { id: 'loan_s', sec: 'cl', label: '短期借入金', v: 1500 },
      { id: 'loan_l', sec: 'fl', label: '長期借入金', v: 1000 },
      { id: 'equity', sec: 'eq', label: '純資産', v: 1200 },
    ],
  },

  suzukaze: {
    name: 'すずかぜ賃貸ファンド',
    unit: '百万円',
    note: '満室のマンション1棟を、投資家から集めたお金で持つファンドの運営会社。',
    items: [
      { id: 'cash', sec: 'ca', label: '現金・預金', v: 30 },
      { id: 'mansion', sec: 'fa', label: '賃貸中のマンション(満室)', v: 270 },
      { id: 'due', sec: 'cl', label: '1年以内に返す出資金(解約の申し込み分)', v: 10 },
      { id: 'inv', sec: 'fl', label: '投資家からの出資金', v: 250 },
      { id: 'equity', sec: 'eq', label: '純資産', v: 40 },
    ],
    flows: [
      { id: 'rent', label: '家賃収入', v: 18 },
      { id: 'cost', label: '管理・修繕・税金', v: -3 },
      { id: 'dist', label: '投資家への分配金', v: -12 },
    ],
  },

  // 最終問題。怪しいところ(FINAL.flags)を仕込んである。
  yumemi: {
    name: 'ゆめみ大家クラブ(運営:ゆめみ開発)',
    unit: '億円',
    note: '「1口100万円から、年7%の分配。元本も安心」とうたう不動産ファンド。',
    items: [
      { id: 'cash', sec: 'ca', label: '現金・預金', v: 10 },
      { id: 'devland', sec: 'ca', label: '販売用不動産(開発中の土地・完成時期未定)', v: 450 },
      { id: 'loan_rel', sec: 'ca', label: '関係会社への貸付金', v: 200 },
      { id: 'recv_rel', sec: 'ca', label: '関係会社への未収入金', v: 50 },
      { id: 'bldg', sec: 'fa', label: '賃貸中のビル', v: 90 },
      { id: 'due', sec: 'cl', label: '1年以内に満期の出資金', v: 300 },
      { id: 'unpaid', sec: 'cl', label: '未払いの分配金', v: 20 },
      { id: 'inv', sec: 'fl', label: '投資家からの出資金(満期1年超)', v: 460 },
      { id: 'equity', sec: 'eq', label: '純資産', v: 20 },
    ],
    flows: [
      { id: 'rent', label: '家賃収入', v: 6 },
      { id: 'dist', label: '投資家への分配金(年7%)', v: -53 },
      { id: 'refund', label: '満期・解約での返金', v: -70 },
      { id: 'newmoney', label: '新しい投資家からの出資', v: 120 },
    ],
  },
};

export function checkBalance() {
  for (const [key, c] of Object.entries(COMPANIES)) {
    const l = c.items.filter((i) => i.sec === 'ca' || i.sec === 'fa').reduce((a, i) => a + i.v, 0);
    const r = c.items.filter((i) => !(i.sec === 'ca' || i.sec === 'fa')).reduce((a, i) => a + i.v, 0);
    if (l !== r) console.warn(`[BS] ${key} が釣り合っていない: 資産 ${l} / 負債+純資産 ${r}`);
  }
}
