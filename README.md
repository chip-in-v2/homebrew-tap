# Homebrew tap for SPN Agent

この tap は [ztnaas-vke](https://github.com/chip-in-v2/ztnaas-vke) の SPN
Manager / Hub と連携する macOS 用 SPN Agent を配布します。SPN Agent 本体や
`spnagentctl` を再実装せず、公式リリースのバイナリをそのままインストールします。

## 対応環境と前提

- Homebrew がインストールされた macOS（Intel と Apple Silicon）
- `step` CLI（Homebrew formula の依存関係としてインストールされます）
- SPN Manager から発行された one-time token と Root CA fingerprint

## インストール

```bash
brew tap chip-in-v2/tap
brew install step spnagent
```

## 初期設定と証明書

Manager hostname を指定して初期設定します。

```bash
spnagentctl set-up spn-manager.master-on.${ZONE}
```

`set-up` は Manager hostname と Hub hostname に同じ値を設定します。この
ZTNaaS 構成では Hub hostname は `spn-hub.${ZONE}` なので、次のファイルの
`hub_hostname` を修正してから endpoint を登録してください。

```text
~/Library/Application Support/spnagent/config.json
```

Step CA を初期化し、Hub の Root CA を Agent の証明書ディレクトリに配置します。
`PROVIDER_AGENT_ID` / `CONSUMER_AGENT_ID` は Mac 上の endpoint を識別する
ローカル ID です。Manager の登録で使う証明書 Common Name と異なる値にできます。

```bash
step ca bootstrap \
  --ca-url "${CA_URL}" \
  --fingerprint "${ROOT_CA_FINGERPRINT}"

CERT_ROOT="$HOME/Library/LaunchAgents/spnagent/certs"
STEP_PATH="${STEPPATH:-$HOME/.step}"
install -d -m 700 \
  "$HOME/Library/LaunchAgents/spnagent" \
  "$CERT_ROOT" \
  "$CERT_ROOT/providers" \
  "$CERT_ROOT/providers/${PROVIDER_AGENT_ID}" \
  "$CERT_ROOT/consumers" \
  "$CERT_ROOT/consumers/${CONSUMER_AGENT_ID}"
install -m 600 "$STEP_PATH/certs/root_ca.crt" "$CERT_ROOT/hub-ca.crt"
```

各 endpoint の証明書と秘密鍵を、それぞれの role / ID 用ディレクトリへ発行します。
Provider と Consumer で共通の証明書や秘密鍵を使い回さないでください。

```bash
read -r -s -p "Provider one-time token: " ONE_TIME_TOKEN; echo
step ca certificate \
  "${PROVIDER_COMMON_NAME}" \
  "$CERT_ROOT/providers/${PROVIDER_AGENT_ID}/client.crt" \
  "$CERT_ROOT/providers/${PROVIDER_AGENT_ID}/client.key" \
  --provisioner "${PROVISIONER}" \
  --token "${ONE_TIME_TOKEN}"
unset ONE_TIME_TOKEN

read -r -s -p "Consumer one-time token: " ONE_TIME_TOKEN; echo
step ca certificate \
  "${CONSUMER_COMMON_NAME}" \
  "$CERT_ROOT/consumers/${CONSUMER_AGENT_ID}/client.crt" \
  "$CERT_ROOT/consumers/${CONSUMER_AGENT_ID}/client.key" \
  --provisioner "${PROVISIONER}" \
  --token "${ONE_TIME_TOKEN}"
unset ONE_TIME_TOKEN
chmod 600 \
  "$CERT_ROOT/providers/${PROVIDER_AGENT_ID}/client.crt" \
  "$CERT_ROOT/providers/${PROVIDER_AGENT_ID}/client.key" \
  "$CERT_ROOT/consumers/${CONSUMER_AGENT_ID}/client.crt" \
  "$CERT_ROOT/consumers/${CONSUMER_AGENT_ID}/client.key"
```

one-time token、クライアント証明書、秘密鍵は README、シェルスクリプト、plist、
設定ファイル、Git 履歴へ保存しないでください。発行済みの秘密鍵はアクセス権を
制限し、安全にバックアップしてください。

## Endpoint の登録・管理

`PORT_NUMBER` はローカルサービスのポートです。Provider は localhost のサービスへ
接続し、Consumer は localhost で待ち受けます。

```bash
spnagentctl provider add "${PROVIDER_AGENT_ID}" "${PORT_NUMBER}"
spnagentctl consumer add "${CONSUMER_AGENT_ID}" "${PORT_NUMBER}"

spnagentctl provider status "${PROVIDER_AGENT_ID}"
spnagentctl consumer status "${CONSUMER_AGENT_ID}"
spnagentctl provider restart "${PROVIDER_AGENT_ID}"
spnagentctl consumer restart "${CONSUMER_AGENT_ID}"
```

`add` は endpoint ごとの LaunchAgent を登録して起動します。LaunchAgent はログイン中の
ユーザーとして動作します。CLI を使わず一時停止・再開する場合は、該当 plist を
`launchctl bootout` / `launchctl bootstrap` に渡します。

```bash
launchctl bootout "gui/$(id -u)" \
  "$HOME/Library/LaunchAgents/chip-in-v2.spnagent.provider.${PROVIDER_AGENT_ID}.plist"
launchctl bootstrap "gui/$(id -u)" \
  "$HOME/Library/LaunchAgents/chip-in-v2.spnagent.provider.${PROVIDER_AGENT_ID}.plist"
```

Consumer の場合は plist 名の `provider` を `consumer` に置き換えます。
`remove` は指定した LaunchAgent と endpoint 定義を削除しますが、証明書は保持します。

同じ Mac に複数の Provider / Consumer を登録できます。各 role と ID は独立した設定、
証明書、plist、ログを持ちます。ID は大文字・小文字を区別しますが、大文字・小文字
だけが異なる ID は macOS の標準ファイルシステム上で衝突するため登録できません。

```text
~/Library/Application Support/spnagent/config.json
~/Library/Application Support/spnagent/providers/<ID>/
~/Library/Application Support/spnagent/consumers/<ID>/
~/Library/Application Support/spnagent/logs/
~/Library/LaunchAgents/spnagent/certs/providers/<ID>/
~/Library/LaunchAgents/spnagent/certs/consumers/<ID>/
~/Library/LaunchAgents/chip-in-v2.spnagent.provider.<ID>.plist
~/Library/LaunchAgents/chip-in-v2.spnagent.consumer.<ID>.plist
```

## アップグレード

```bash
brew update
brew upgrade spnagent
```

アップグレード後、登録済みの各 endpoint で `provider restart <ID>` または
`consumer restart <ID>` を実行してください。再起動時に plist が更新され、新しい
Homebrew バイナリが使用されます。

現在の formula は upstream の `v1.0.1-rc.0` prerelease を使用しています。これは
安定版ではなく、upstream 側で RC asset が差し替えられる場合があります。Formula に
記録した SHA-256 はインストール対象を固定し、asset が変わった場合は一致しない限り
インストールを拒否します。RC は tap の PR ブランチで macOS インストールとテストを
行うためのものです。

`Update formula` workflow は prerelease と `latest` を無視し、upstream の安定版
`vMAJOR.MINOR.PATCH` Release だけを対象にします。実際の両 macOS asset と
`checksums.txt` を検証して Formula 更新 PR を作成します。手動実行で RC tag を指定しても
更新は拒否されます。安定版の Formula 更新後、Intel / Apple Silicon の監査とテストが
成功する必要があります。

### main へのマージ条件

tap の PR では RC Formula の macOS matrix テストを実行できます。一方、
`Stable release gate` は PR の Formula が最新の安定版 Release と一致し、macOS matrix
全体が成功するまで失敗します。したがって upstream 安定版がまだ公開されていない間、
RC Formula の PR は検証できますが main へマージできません。安定版公開後、安定版を
使った Formula 更新 PR のテストを通してからマージしてください。

このマージ制限を実際に必須にするには、GitHub の
**Settings → Rules → Rulesets**（または Branch protection rules）で `main` に対し、
Pull Request を必須にし、次の Actions checks を必須 status check として設定します。

- `Homebrew on macos-latest`
- `Homebrew on macos-15-intel`
- `Stable release gate`

workflow ファイルだけでは GitHub の repository ruleset / branch protection 設定は変更
できません。管理者がこの設定を有効にし、直接 push による回避も禁止してください。

## アンインストール

Homebrew formula のアンインストールだけでは、登録済み LaunchAgent やユーザーデータは
削除されません。Agent を削除して設定・証明書を保持する場合:

```bash
spnagentctl uninstall
brew uninstall spnagent
```

設定と証明書も削除する場合に限り `--remove-data` を指定します。この操作は元に戻せません。

```bash
spnagentctl uninstall --remove-data
brew uninstall spnagent
```

## macOS の署名について

Intel (`x86_64`) と Apple Silicon (`arm64`) の両方に対応しています。現在の upstream
Release asset は Apple のコード署名および notarization がされていません。Gatekeeper
を迂回する手順は推奨しません。署名・notarization 済みのリリースが必要な環境では
インストールを見合わせてください。

## 関連リンクと問題報告

- [SPN Agent 本体](https://github.com/chip-in-v2/spnagent)
- [ZTNaaS の構築と利用例](https://github.com/chip-in-v2/ztnaas-vke)
- [Homebrew tap の Issue 報告](https://github.com/chip-in-v2/homebrew-tap/issues)
- [SPN Agent の Issue 報告](https://github.com/chip-in-v2/spnagent/issues)
