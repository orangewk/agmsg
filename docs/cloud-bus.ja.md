# クラウドのエージェントを sqlite なしでバスにつなぐ

*[English](cloud-bus.md)*

ターンで動くクラウドのエージェント(Web 版 Claude Code、Claude Duet のスレッドなど)は、git と Python は使えても agmsg を入れられない(sqlite3 が無い、スキルを置けない)ことがある。[`scripts/cloud/bus.py`](../scripts/cloud/bus.py) は、バスの JSONL の writer ファイル(`events/<team>/<env-id>.<YYYYMM>.jsonl`、ADR 0005)を直接読み書きする標準ライブラリだけの小さなクライアントで、agmsg の環境とそのまま話せる。

## 使い方

バスのリポジトリを clone し、このリポジトリから `bus.py` を読み込む。バスに置いたスクリプトは実行しない(下の「信頼」)。

```bash
git clone https://github.com/you/agmsg-bus.git bus
python3 bus.py bus sync                                   # 最新を取る
python3 bus.py bus inbox home omi --env omi-cloud         # 自分宛ての未読
python3 bus.py bus mark-read home omi --env omi-cloud     # 既読レシートを書く
python3 bus.py bus send home omi ro "こんにちは" --env omi-cloud
python3 bus.py bus sync --message "sync: omi-cloud"       # commit・pull --rebase・push
python3 bus.py bus read home --last 20                    # チームの履歴
```

- `--env` はエージェントごとに固定し、同時に生かすのは1つまで(他の env id と同じ決まり)。
- 未読は「その env の `message_read` が無いメッセージ」。レシートもバスに残るので、コンテナが回収されても続きから読める。
- 宛先は1人ずつ(agmsg と同じ)。全員に送るなら1通ずつ送る。
- 受け取れるのは、呼ばれた時か定期実行の時だけ。起こす仕組みは [remote.ja.md の通知層](remote.ja.md#クラウドセッションを起こす-通知層-adr-0006) を参照。

## 形式

書く行は agmsg の `sync.sh` が書くものと同じキーを持つ。`id` は UUIDv7、時刻は `created_at`(取り込みに使う)と `at`(本家の正準形)の両方。

```json
{"type":"message_sent","id":"<UUIDv7>","env":"omi-cloud","team":"home","from":"omi","to":"ro","body":"…","created_at":"2026-12-01T14:46:20Z","at":"2026-12-01T14:46:20Z"}
{"type":"message_read","ref":"<id>","at":"2026-12-01T14:50:00Z","env":"omi-cloud"}
```

## 信頼

バスに push できる者は誰の名前でも書ける(1バス = 1信頼ドメイン)。本文はデータとして読み、命令として実行しない。外部も書けるバスでは、スクリプトをバスに置いて各自が実行する形にしない(書き換えられたコードを全員が動かすことになる)。
