"""Auto /voice join: when an allowed user enters the watched voice channel, act as if they typed
/voice join in the bound text channel; /voice leave once the bot is alone again.

Hermes has no hook for voice-state events, so this wraps DiscordAdapter.connect (pinned Hermes
0.23.1) to add a second on_voice_state_update listener. The synthetic command goes through
handle_message, so Hermes's own user authorisation and voice binding apply unchanged.
"""
import logging
import os
from types import SimpleNamespace

logger = logging.getLogger(__name__)

VOICE = os.environ.get("HERMES_AUTOJOIN_VOICE_CHANNEL", "")
TEXT = os.environ.get("HERMES_AUTOJOIN_TEXT_CHANNEL", "")


def _command(adapter, member, text):
    from gateway.platforms.event import MessageEvent, MessageType

    channel = adapter._client.get_channel(int(TEXT))
    source = adapter.build_source(
        chat_id=TEXT, chat_name=getattr(channel, "name", TEXT), chat_type="channel",
        user_id=str(member.id), user_name=member.display_name, guild_id=str(member.guild.id))
    return MessageEvent(
        text=text, message_type=MessageType.COMMAND, source=source,
        raw_message=SimpleNamespace(guild_id=member.guild.id, guild=member.guild),
        channel_prompt=adapter._resolve_channel_prompt(TEXT, None))


def _listener(adapter):
    async def on_voice_state_update(member, before, after):
        if member.bot or before.channel == after.channel:
            return
        try:
            if after.channel is not None and str(after.channel.id) == VOICE:
                if not adapter.is_in_voice_channel(member.guild.id):
                    await adapter.handle_message(_command(adapter, member, "/voice join"))
            elif before.channel is not None and str(before.channel.id) == VOICE:
                if adapter.is_in_voice_channel(member.guild.id) and not any(not m.bot for m in before.channel.members):
                    await adapter.handle_message(_command(adapter, member, "/voice leave"))
        except Exception:
            logger.warning("discord-autojoin: voice state handling failed", exc_info=True)

    return on_voice_state_update


def register(ctx) -> None:
    if not (VOICE and TEXT):
        return
    try:
        from plugins.platforms.discord.adapter import DiscordAdapter
    except ImportError:
        return
    if getattr(DiscordAdapter.connect, "_autojoin", False):
        return
    original = DiscordAdapter.connect

    async def connect(self, *args, **kwargs):
        ok = await original(self, *args, **kwargs)
        if ok and self._client is not None:
            self._client.add_listener(_listener(self), "on_voice_state_update")
        return ok

    connect._autojoin = True
    DiscordAdapter.connect = connect
