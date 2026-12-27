class Spnagent < Formula
  desc "SPN Agent binaries and macOS LaunchAgent management CLI"
  homepage "https://github.com/chip-in-v2/spnagent"
  version "1.0.1-rc.0"
  license "Apache-2.0"

  on_macos do
    on_arm do
      url "https://github.com/chip-in-v2/spnagent/releases/download/" \
          "v#{version}/spnagent-v#{version}-aarch64-apple-darwin.tar.gz"
      sha256 "6b575a23f4215add4d7b9118ce25d35f50cf54530e7a96108ca99651f95d4966"
    end

    on_intel do
      url "https://github.com/chip-in-v2/spnagent/releases/download/" \
          "v#{version}/spnagent-v#{version}-x86_64-apple-darwin.tar.gz"
      sha256 "a5ca205e83763378955be4e70fd42e6425e6ea62af8c2e2da23eeb0d7a9ff211"
    end
  end

  depends_on :macos
  depends_on "step"

  def install
    bin.install "spnagent-consumer", "spnagent-provider", "spnagentctl"
  end

  def caveats
    <<~EOS
      SPN Agent is a macOS client for the SPN Manager used by ztnaas-vke.

      First configure the Manager and Hub:
        spnagentctl set-up spn-manager.master-on.${ZONE}

      set-up initially assigns the same hostname to Manager and Hub. This
      deployment uses spn-hub.${ZONE}; edit hub_hostname in:
        ~/Library/Application Support/spnagent/config.json

      Install the Manager-issued client certificate and key for each endpoint
      under ~/Library/LaunchAgents/spnagent/certs/{providers,consumers}/<ID>/
      before registering it. Protect private keys and one-time tokens; never
      commit credentials.

      provider add / consumer add starts and registers its LaunchAgent.
      Use provider restart <ID> or consumer restart <ID> to reload one. To
      stop one without removing its definition, boot it out with launchctl:
        launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/chip-in-v2.spnagent.provider.<ID>.plist
        launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/chip-in-v2.spnagent.consumer.<ID>.plist
      Use launchctl bootstrap gui/$(id -u) <plist-path> to start it again.
      provider remove <ID> / consumer remove <ID> unregisters an endpoint
      while retaining its certificates.

      After upgrading spnagent, run provider restart <ID> or consumer restart
      <ID> for every registered endpoint so its LaunchAgent uses the new binary.

      These release binaries are not signed or notarized. Do not bypass
      Gatekeeper; use a signed and notarized release for managed deployments.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/spnagentctl --version")
    system "#{bin}/spnagentctl", "--help"
  end
end
