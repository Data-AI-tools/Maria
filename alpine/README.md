# Maria or Joseph under Alpine

Containers to try Maria or Joseph under Alpine, one at a time, on a single port.

| Container | What it does |
| --- | --- |
| `maria` or `joseph` | The tool you chose, built from its sources with Hesychia |
| `ai` | Holds Qwen3 4B and answers the tool; it stays loaded when you change tool |
| `data` | Holds the datasets of both tools; each tool only sees its own |
| `nginx` | The single door, http://127.0.0.1:8080/, on this computer only |

## Start

Docker is all you need. The repositories of Maria and Joseph are private, so the build asks for a GitHub token that can read them: `gh auth token` gives one if you use GitHub's command line, otherwise [create one](https://github.com/settings/personal-access-tokens/new) with “Contents: read-only” on both. It is only used to download, and is not kept in the images.

```sh
export GITHUB_TOKEN=$(gh auth token)      # or the token you created
docker compose up --build                 # Maria
APP=joseph docker compose up --build      # Joseph, in her place
```

Run these in this folder, then open http://127.0.0.1:8080/. Without `--build`, the images already built are used, and no token is needed; with it, new versions of Hesychia, Maria and Joseph are downloaded. The first build takes a few minutes.

The first time, Qwen is downloaded too (2.5 GB). The page works meanwhile, and its question field opens when the model is ready. A download that stops goes on where it was.

Starting one tool replaces the other; what each one saved stays. Ctrl-C stops everything, and so does `docker compose down`. `docker compose down -v` also **deletes the datasets and the model**.

## Good to know

- **Memory.** On a Mac, give Docker 4 GB (Settings, Resources). The model answers with 3 GB for its container.
- **Speed.** On a Mac, Docker cannot use the graphics chip. `hsy run`, without Docker, can.
- **Closing the page.** The tool stops a few seconds after its last tab closes, then its container starts again by itself. The model stays loaded until you stop everything.
- **Another port.** `PORT=9000 docker compose up`.
- **Signing in to a service, in Joseph.** The return address to register is `http://127.0.0.1:8080/signed-in`: open Joseph with `127.0.0.1`, not `localhost`.
- **A service on your own computer, in Joseph.** From a container, `127.0.0.1` is the container itself: use `host.docker.internal`.
- **Another version.** `HESYCHIA_REF`, `MARIA_REF` and `JOSEPH_REF` take a branch, a tag or a commit.

## The datasets

```sh
docker compose cp data:/datasets ./backup                        # save them all
docker compose cp ~/.maria/. data:/datasets/maria                # bring what Maria saved without Docker
docker compose exec -u root data chown -R keeper /datasets       # needed after bringing files
```

## How it is made

`Dockerfile` builds Hesychia from its sources on Alpine, then each program; what runs only holds Alpine, one program and, for Joseph, OpenSSL. `ai/` is a small Hesychia program that holds the model. It is told what to sort and answers with one word among a few. Each question starts afresh from the rules of the tool that asks, kept apart for each, so nothing passes from Joseph to Maria.

Two variables of each tool make this possible, and change nothing when they are absent: `MARIA_AI` or `JOSEPH_AI`, the address of the model, and `MARIA_LISTEN` or `JOSEPH_LISTEN`, the address to listen on. The tools still refuse any page that does not come from this computer.

`ai/tests/service.sh` has Maria use this program and checks both for memory leaks; it needs `hsy`, valgrind and python3, not Docker.
