#!/bin/zsh
# ledger の実レシート写真を OCR して、テストと Web 版のサンプルを作る。
# 写真も OCR 結果も個人のものなので git には入れない(.gitignore 済み)。
cd "${0:A:h}"
SRC=~/obVault/30_Areas/ledger/documents/2026
mkdir -p Tests/ReceiptCoreTests/fixtures web/samples
swift build -c release 2>&1 | tail -1
for f in $SRC/*.JPG; do
  b=$(basename $f .JPG)
  .build/release/receipt-cli ocr $f > Tests/ReceiptCoreTests/fixtures/$b.json
  sips -s format jpeg -s formatOptions 70 -Z 1600 $f --out web/samples/$b.jpg > /dev/null
done
ls web/samples | wc -l | xargs echo "サンプル枚数:"
