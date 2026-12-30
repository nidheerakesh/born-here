# On the web

One container holds the page at `/` and, when built with `WITH_GAME=1`, the game itself at `/play/`. It runs anywhere that runs containers. The address is meant to be `bornhere.nidhee.tech`; the portfolio at `nidhee.tech` is not touched.

Try it here: `docker build -f deploy/Dockerfile -t born-here . && docker run -p 8080:8080 born-here`, then open http://localhost:8080.

## On a server of your own

1. In the DNS settings of nidhee.tech add an `A` record: name `bornhere`, value the server's address.
2. On the server, with Docker and this repository: `docker compose -f deploy/compose.yaml up -d --build`. It gets its HTTPS certificate by itself; ports 80 and 443 must be open.

For the game as well, put `WITH_GAME=1` before the command.

## On a container host

Point it at `deploy/Dockerfile` with the root of the repository as the build folder and port 8080. Add `bornhere.nidhee.tech` as a custom domain there, then make the `CNAME` record named `bornhere` that it shows you. The host brings the HTTPS.

## The game in a browser

- It uses Godot's browser renderer, which is simpler than the one on the desktop, so light and shadows differ a little.
- The first visit downloads about 60 MB. It needs WebGL 2 and a computer; phones are not a target yet.
- Each visitor plays alone, on their own machine. The shared town is milestone 2.
