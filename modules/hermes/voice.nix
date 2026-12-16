{pkgs, ...}: let
  # Text channel whose prompt voice turns use, and the voice channel Hermes auto-joins.
  voiceTextChannel = "1555971905230602351";
  voiceChannel = ""; # empty = no auto-join
  # Hermes finds Opus via ctypes.util.find_library, which can't see Nix store
  # libs; this plugin preloads it so Discord voice channels work.
  opus = pkgs.runCommand "opus" {} ''
    mkdir $out
    cat > $out/plugin.yaml <<'EOF'
    name: opus
    label: Opus
    kind: standalone
    version: 1.0.0
    description: Preloads libopus from the Nix store for Discord voice.
    EOF
    cat > $out/__init__.py <<'EOF'
    def register(ctx) -> None:
        try:
            import discord
        except ImportError:
            return
        if not discord.opus.is_loaded():
            discord.opus.load_opus("${pkgs.libopus}/lib/libopus.so.0")
    EOF
  '';
  # Joins voiceChannel when you do, leaves when you're gone (discord-autojoin/__init__.py).
  autojoin = pkgs.runCommand "discord-autojoin" {} ''
    mkdir $out
    cp ${./discord-autojoin/__init__.py} $out/__init__.py
    cat > $out/plugin.yaml <<'EOF'
    name: discord-autojoin
    label: Discord voice auto-join
    kind: standalone
    version: 1.0.0
    description: Runs /voice join when an allowed user enters the watched voice channel.
    EOF
  '';
in {
  services.hermes-agent = {
    extraPlugins = [opus autojoin];
    environment = {
      HERMES_AUTOJOIN_VOICE_CHANNEL = voiceChannel;
      HERMES_AUTOJOIN_TEXT_CHANNEL = voiceTextChannel;
      # faster-whisper defaults to 4 CPU threads; 8 (the P-cores) is 2.6x faster. The iGPU isn't
      # usable: CTranslate2 has no Intel backend, whisper.cpp on Vulkan was 2.6x slower than CPU.
      OMP_NUM_THREADS = "8";
    };
    # Local Piper TTS for voice replies; not in the default package groups.
    extraDependencyGroups = ["piper"];
    settings = {
      # Voice notes transcribed on nas1 (faster-whisper); nothing leaves the box.
      stt = {
        enabled = true;
        provider = "local";
        language = "en"; # pinned: auto-detect can mistake accented English for another language
        echo_transcripts = false; # don't post transcripts back into chats
        local = {
          # English-only, much smaller than large-v3-turbo (~3 s per utterance); medium.en if accuracy suffers.
          model = "small.en";
          device = "cpu";
          compute_type = "int8";
        };
      };
      # Voice-channel speech inherits the prompt of the text channel /voice join ran in.
      discord.channel_prompts.${voiceTextChannel} = ''
        Replies here are spoken aloud. Answer in one to three short sentences of plain speech:
        no lists, no markdown, no long explanations. Don't use tools unless the question needs live data.
      '';
      # Spoken replies with Piper on nas1 too (default Edge TTS is Microsoft's cloud).
      tts = {
        provider = "piper";
        piper.voice = "en_US-lessac-medium";
      };
    };
  };
}
