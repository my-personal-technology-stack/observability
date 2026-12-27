# Observability

Shows what the Docker containers of a machine are doing: processor, memory, network and
logs, in one place. For anyone who runs several projects with Docker on the same computer.

One copy is enough for the whole machine. Containers are discovered automatically: nothing
has to be added to the projects.

## Requirements

- Git
- Docker with Docker Compose 2.20 or later, and Linux containers

## Getting started

```bash
git clone https://github.com/my-personal-technology-stack/observability.git
cd observability
cp .env.example .env
```

Write a password after `GRAFANA_ADMIN_PASSWORD=` in `.env`, then start the stack:

```bash
docker compose up -d
```

Open http://localhost:3000 and log in with the user `admin` and this password. The
dashboard is in **Dashboards > Docker > Docker Overview**.

## Services

| Service | Role | Address | Variable |
|---|---|---|---|
| Grafana | Dashboards and search in the logs | http://localhost:3000 | `GRAFANA_PORT` |
| Prometheus | Stores the metrics | http://localhost:9090 | `PROMETHEUS_PORT` |
| Loki | Stores the logs | http://localhost:3100 | `LOKI_PORT` |
| Grafana Alloy | Collects the logs | http://localhost:12345 | `ALLOY_PORT` |
| cAdvisor | Measures the containers | None: used by Prometheus only | |

If a port is already used, change its variable in `.env` and run `docker compose up -d`
again.

## Using the dashboard

- The **Container** list at the top filters the graphs and the logs together.
- **Recent errors** shows the lines that contain `error`, `fatal`, `panic` or `exception`.
- To write your own search, open **Explore**, choose **Loki**, and start from
  `{job="docker"}`.

## Data

- Metrics and logs are kept for 15 days.
- `docker compose down` stops the stack and keeps the data.
- `docker compose down -v` deletes the data. There is no way back.

## Changing the configuration

| To change | File |
|---|---|
| The dashboard | `config/grafana/dashboards/` |
| What Prometheus measures, and how often | `config/prometheus/prometheus.yml` |
| Which logs are collected | `config/alloy/config.alloy` |
| How long the logs are kept | `config/loki/config.yml` |
| How long the metrics are kept, the version of an image | `docker-compose.yml` |

After a change, run `docker compose up -d --force-recreate`.

A dashboard edited in Grafana is not saved in Git: export it as JSON and replace the file.

## Security

- cAdvisor and Alloy can see the whole machine through Docker. Use this stack locally,
  never open it to the Internet.
- Every address answers only on the machine itself (`127.0.0.1`).
- Loki and Prometheus have no password.

## Troubleshooting

| Symptom | Likely cause | Solution |
|---|---|---|
| `Set GRAFANA_ADMIN_PASSWORD` | `.env` is missing, or the password is empty | Create `.env` and fill it in |
| `port is already allocated` | Another application uses the port | Change the variable of the port in `.env` |
| Password refused after changing it in `.env` | It is only read at the first start | Change it in Grafana |
| No logs in Grafana | Alloy cannot reach Docker or Loki | `docker compose logs alloy loki` |
| Empty graphs, but the logs work | cAdvisor does not know the names of the containers | `docker compose logs cadvisor` |

## Contributing

1. Create a branch from `develop`: `feature/`, `fix/`, `refactor/` or `doc/`.
2. Bump `VERSION` in `.env.example` in the first commit.
3. Open a Pull Request to `develop`.

The CI starts the stack and checks that the metrics and the logs reach Grafana
(`tests/stack.test.sh`).

The complete rules are in the
[Git conventions](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/git-conventions.md).

## Bricks

This repository uses the base of
[new-project-start](https://github.com/my-personal-technology-stack/new-project-start).
The `.bricks` file gives its version. To update it, see
[Starting a project](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/starting-a-project.md#update-a-brick).
