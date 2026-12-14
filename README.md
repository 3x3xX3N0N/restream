# restream

Our own multistream relay ("bounce box"). OBS streams once to this box,
and it forwards that stream to Twitch, Rumble and Kick at the same time.
It doesn't re-encode, so a $5 1 GB Vultr box is enough.

    OBS --> relay box :1935 --> Twitch (rtmp)
                            --> Rumble (rtmp)
                            --> Kick   (rtmps, via ffmpeg copy)

## Install on a new box

1. Create a fresh Ubuntu 24.04 VPS (Vultr vc2-1c-1gb, with your SSH key).
2. On your own machine, in this repo:

       cp .env.example .env      # fill in keys (from bloomverdantly-accounts.env)
       ./deploy.sh <box-ip>

   This copies the repo and .env to the box and runs install.sh, which
   installs nginx + rtmp + ffmpeg, locks down SSH (keys only), opens only
   ports 22 and 1935, and starts the relay.
3. In OBS (the "Multistream" profile):
   Server `rtmp://<box-ip>/live`, Stream key = RESTREAM_INGEST_KEY.

Already on the box? Run `sudo ./install.sh` from the repo dir with .env next
to it. It's safe to re-run after changing keys.

## Notes

- Only the ingest key can stream in. Anyone else is refused.
- Rumble static keys need a live-stream template (placeholder video)
  assigned at rumble.com/account/static-stream-key, or Rumble says
  "Invalid stream key".
- Leave a platform's key empty in .env to skip that platform.
- Logs: `journalctl -u nginx`, `/var/log/nginx/error.log`.
