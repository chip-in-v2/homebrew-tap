class Spnagent < Formula
  desc "SPN Agent binaries and macOS LaunchAgent management CLI"
  homepage "https://github.com/chip-in-v2/spnagent"
  version "1.0.1"
  license "Apache-2.0"

  on_macos do
    on_arm do
      url "https://github.com/chip-in-v2/spnagent/releases/download/" \
          "v#{version}/spnagent-v#{version}-aarch64-apple-darwin.tar.gz"
      sha256 "afcb1fcac383f2b3ada14dec8a253bc86cc21e81747c0b1e3b7d1938de9115d8"
    end

    on_intel do
      url "https://github.com/chip-in-v2/spnagent/releases/download/" \
          "v#{version}/spnagent-v#{version}-x86_64-apple-darwin.tar.gz"
      sha256 "e02371595877fbfcf1e2c7b3f7c5cb4346128ffa5d3193b8bbd8051bbddfd2fb"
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
