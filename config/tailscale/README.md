# SSH over Tailscale (example)

Replace `<your-tailnet-ip>` with the phone's own tailnet address
(`tailscale ip -4` on the phone). Do not copy anyone else's address.

`/etc/ssh/sshd_config.d/16-phone-tailscale.conf`:

```
ListenAddress <your-tailnet-ip>
PasswordAuthentication no
```

`/etc/sysctl.d/60-pixel8-nonlocal-bind.conf` (lets sshd bind before the
tailnet address exists at boot):

```
net.ipv4.ip_nonlocal_bind=1
```

Then `sshd -t` and restart sshd. Keep key-only authentication; the
built-in Tailscale SSH feature is not required.
