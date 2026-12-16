# Act Natural (prototype)

One searcher, some hiders, and a supermarket full of idiots. Everyone is a capsule in a hat.

**The question this answers:** do people laugh while playing with plain capsule characters?

## Run it

1. Install Godot 4.5 or newer (standard version) from https://godotengine.org/download
2. Unzip this folder. In Godot's project list, choose **Import** and pick `project.godot`.
3. Press **F5**.

Alone? Use **Practice as the searcher** or **Practice as a hider**. Bots fill the other seats.

## Controls

| | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move / look | WASD / mouse | Sticks |
| Act natural (hider) or swing net (searcher) | Click or E | A |
| Costume move | Space | X |
| Free the mouse | Esc | |

"Act natural" does whatever fits: whisper to a melon, sigh at a freezer, wait in line at Register 0.
When the jingle plays, it salutes the Head Cabbage. Do that quickly.

## Play with friends

- **Same Wi-Fi:** one person hosts. The others type the host's local IP address and press Join.
- **Over the internet:** the host forwards UDP port 7777, or everyone joins the same VPN (Tailscale, for example).
- **Two windows on one computer:** Debug > Customize Run Instances, enable multiple instances, press F5, then host in one and join in the other with the address left blank.

The searcher role rotates each round. With two players, a bot fills the second hider seat.

## Change things

| File | What's in it |
| --- | --- |
| `scripts/tuning.gd` | Every number and every joke. Start here. |
| `scripts/sim.gd` | The rules and NPC brains. Runs only on the host. |
| `scripts/store.gd` | The map: shelves, spots, looks |
| `scripts/puppet.gd` | Characters, hats and silly animations |
| `scripts/sfx.gd` | Placeholder sounds, including the jingle |
| `scripts/main.gd` | Menus, networking, camera |

To play 40 rounds without graphics after changing numbers:
`godot --headless -s res://tests/sim_test.gd`

## Known gaps

- Your own movement waits for the host's reply, so it may feel laggy over a slow connection.
- The host's computer knows who the hiders are. Other players' computers are not told.
- Caught hiders lie on the floor and watch. Geese come later.
