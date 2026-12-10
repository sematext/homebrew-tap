cask "sematext-agent-beta" do
  arch arm: "arm64", intel: "amd64"

  version "4.13.0-rc.3"
  sha256 arm:   "182fc552361c3ce1081c8160429584ef25f16907f9ea5153861bb667866bcc07",
         intel: "4376981a44ddaf3d39482a82de44af9d3540a080c72634aad47a250fc4dae4c0"

  url "https://pub-repo.sematext.com/macos/sematext-agent/#{version}/st-agent_#{version}_darwin_#{arch}.tar.gz"
  name "Sematext Agent (beta)"
  desc "Beta channel of the Sematext Agent: release candidates and stable releases"
  homepage "https://sematext.com/docs/agents/sematext-agent/"

  livecheck do
    skip "Published by the Sematext Agent release pipeline"
  end

  conflicts_with cask: "sematext-agent"

  binary "st-agent"

  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{staged_path}}/st-agent"]
    # An existing config means this is an upgrade: reinstall the daemon from
    # the new binary. The file is root-only, so only its presence is checked.
    if_path_exists "/opt/spm/properties/infra.properties" do
      # Homebrew runs sudo -E, so pin SPM_ROOT: the check above is for /opt/spm.
      run "{{staged_path}}/st-agent", args: ["macos-service", "install"], sudo: true,
                                      env: { "SPM_ROOT" => "/opt/spm" }
    end
  end

  uninstall launchctl: "com.sematext.agent",
            delete:    "/opt/spm/spm-monitor/bin/st-agent"

  # Takes AI Agent Watch out of the agents' settings before /opt/spm goes. Not
  # in uninstall: brew upgrade runs that stanza too. A script takes no env:,
  # so /usr/bin/env pins SPM_ROOT to /opt/spm as the postflight does; brew
  # drops a caller's SPM_ROOT already, so this is a second guard.
  zap script: {
        executable:   "/usr/bin/env",
        args:         ["SPM_ROOT=/opt/spm", "#{staged_path}/st-agent", "ai-agent-watch", "remove"],
        sudo:         true,
        must_succeed: false,
      },
      delete: "/opt/spm"

  caveats <<~EOS
    Sematext Agent runs as a root LaunchDaemon. Install and start it with your
    Infra App token:

      sudo st-agent macos-service install --infra-token <token> --region eu

    To have AI Agent Watch see Claude Code, Codex, OpenCode and pi on this Mac,
    set them up with:

      sudo st-agent ai-agent-watch install

    brew upgrade reinstalls the daemon (one sudo prompt). Config and tokens
    stay in /opt/spm until `brew uninstall --zap sematext/tap/sematext-agent-beta`, which
    also takes AI Agent Watch out of the agents' settings. A plain brew
    uninstall leaves it there: the AI CLIs keep sending prompts, tool calls
    and their results to 127.0.0.1:4347 and 4349, to whoever listens there.
    Before a plain uninstall, take it out with:

      sudo st-agent ai-agent-watch remove
  EOS
end
