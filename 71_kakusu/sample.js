// サンプル画像をその場で描く(顔・表札・画面の文字・位置情報つき)。実在の人物・住所ではない。
async function makeSample() {
  const W = 1200, H = 800, c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const sky = g.createLinearGradient(0, 0, 0, H);
  sky.addColorStop(0, '#9fd0f2'); sky.addColorStop(1, '#e8f3fb');
  g.fillStyle = sky; g.fillRect(0, 0, W, H);
  g.fillStyle = '#7bb26b'; g.fillRect(0, 640, W, 160);
  // 家
  g.fillStyle = '#e9dcc3'; g.fillRect(60, 220, 480, 430);
  g.fillStyle = '#a2503c'; g.beginPath(); g.moveTo(30, 230); g.lineTo(300, 80); g.lineTo(570, 230); g.fill();
  g.fillStyle = '#6b4a35'; g.fillRect(250, 420, 110, 230);
  g.fillStyle = '#fff'; g.fillRect(380, 440, 120, 60);          // 表札
  g.fillStyle = '#222'; g.font = 'bold 34px sans-serif'; g.fillText('山田', 410, 482);
  g.fillStyle = '#fff'; g.fillRect(90, 270, 130, 100); g.fillRect(380, 270, 130, 100);
  g.fillStyle = '#222'; g.font = '22px sans-serif';
  g.fillText('京都市左京区○○町1-2-3', 70, 690);                  // 住所の看板
  // 人物
  g.fillStyle = '#3d5a80'; g.fillRect(720, 430, 150, 230);
  g.fillStyle = '#f2c6a0'; g.beginPath(); g.arc(795, 380, 70, 0, 7); g.fill();
  g.fillStyle = '#222'; g.beginPath(); g.arc(770, 372, 7, 0, 7); g.arc(820, 372, 7, 0, 7); g.fill();
  g.lineWidth = 4; g.strokeStyle = '#222'; g.beginPath(); g.arc(795, 395, 25, 0.2, Math.PI - 0.2); g.stroke();
  g.fillStyle = '#3a2a22'; g.beginPath(); g.arc(795, 360, 72, Math.PI, 0); g.fill();
  // 画面
  g.fillStyle = '#222'; g.fillRect(900, 470, 240, 150);
  g.fillStyle = '#d7f0ff'; g.fillRect(910, 480, 220, 130);
  g.fillStyle = '#123'; g.font = '16px monospace';
  g.fillText('学籍番号', 925, 515); g.fillText('20-1234567', 925, 545); g.fillText('mail: yamada@example.jp', 925, 575);
  const blob = await new Promise((r) => c.toBlob(r, 'image/jpeg', 0.9));
  const bytes = new Uint8Array(await blob.arrayBuffer());
  return new File([EXIF.build(bytes, 35.0116, 135.7681)], 'sample.jpg', { type: 'image/jpeg' });
}
