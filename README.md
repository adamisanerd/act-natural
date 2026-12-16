# Act Natural (prototype)

One searcher, some hiders, and a supermarket full of idiots. Everyone is taking it very seriously.

**The question this answers:** do people laugh?

## Play in a browser

Works on computers and phones. No install.

1. One person picks **Host a game with friends** and presses **Copy invite link**.
2. Friends open the link, or type the 5-letter room code.
3. Everyone picks a costume, then the host opens the doors.

The host's browser runs the game, so that tab has to stay open. On a computer the host can switch away to send the link. On a phone, friends wait at the door until the host comes back. On a phone, use the left thumb to walk, the right thumb to look, and the big buttons to act.

## Run it from Godot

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

"Act natural" does whatever fits: whisper to a melon, sigh at a freezer, be amazed by free cheese, wait in line for the one closed register.
When the jingle plays, it salutes the Head Cabbage. Do that quickly.

## Play with friends (desktop version)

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
| `scripts/puppet.gd` | Silly animations |
| `scripts/looks.gd` | What every character and costume looks like |
| `scripts/kit.gd` | Builds the clay-style models |
| `art/` | Logo, and the Fredoka font (SIL Open Font License) |
| `scripts/sfx.gd` | Placeholder sounds, including the jingle |
| `scripts/main.gd` | Menus, networking, camera |
| `scripts/online.gd` | Browser multiplayer: room codes and connections |
| `scripts/touch.gd` | Phone controls |

To play 40 rounds without graphics after changing numbers:
`godot --headless -s res://tests/sim_test.gd`

## Build and host the browser version

In Godot: **Project > Export > Web > Export Project** (install the export templates when asked). It lands in `build/web`.
Any static file host works, including GitHub Pages. It needs HTTPS for online play.

- **Matchmaking** uses the PeerJS project's free public server, which comes with no uptime promise. Before a real launch, run your own [PeerServer](https://github.com/peers/peerjs-server) and change `MATCHMAKER` in `scripts/tuning.gd`.
- **Connections are direct between players**, so players' browsers can see each other's IP addresses.

## Known gaps

- Some networks block direct connections. The game then tries the PeerJS project's shared relay (TURN) servers, which may be busy or down. For a real launch, use your own and change `ICE` in `scripts/online.gd`.
- If joining fails, the message ends in a code. M1: the matchmaker isn't answering. H1: the host isn't answering. N1: a network is blocking the connection.
- Browser and desktop players can't join each other yet.

- Your own movement waits for the host's reply, so it may feel laggy over a slow connection.
- The host's computer or browser knows who the hiders are. Other players' computers are not told.
- Caught hiders lie on the floor and watch. Geese come later.
