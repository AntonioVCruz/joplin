#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(git -C "$script_dir" rev-parse --show-toplevel)"
source_revision="$(git -C "$repo_dir" rev-parse "${JOPLIN_SOURCE_REVISION:-HEAD}^{commit}")"
state_dir="${JOPLIN_E2E_STATE_DIR:-${TMPDIR:-/tmp}/joplin-web-e2e-${UID}}"
container="joplin-web-e2e-${UID}"
port="${JOPLIN_E2E_PORT:-18088}"
action="${1:-install}"
python="${JOPLIN_E2E_PYTHON:-python3}"

command -v docker >/dev/null || { echo 'Docker is required.' >&2; exit 1; }
docker info >/dev/null
[[ "$port" =~ ^[0-9]+$ ]] && (( port > 1023 && port < 65536 )) || { echo 'Use an unprivileged TCP port.' >&2; exit 1; }
mkdir -p "$state_dir"
state_dir="$(cd -- "$state_dir" && pwd)"
case "$state_dir/" in "$repo_dir/"*) echo 'State must be outside the checkout.' >&2; exit 1;; esac

exists() { docker container inspect "$container" >/dev/null 2>&1; }
owned() {
	[[ "$(docker inspect --format '{{index .Config.Labels "joplin.e2e.owner"}}' "$container")" == "$UID" ]]
}
ready() {
	"$python" - "$port" <<'PY'
import sys
import urllib.request
base = 'http://127.0.0.1:' + sys.argv[1]
with urllib.request.urlopen(base + '/', timeout=5) as response:
    assert response.status == 200
    assert response.headers['Cross-Origin-Opener-Policy'] == 'same-origin'
    assert response.headers['Cross-Origin-Embedder-Policy'] == 'require-corp'
    assert b'id="root"' in response.read()
for filename in ['app.bundle.js', 'serviceWorker.bundle.js']:
    request = urllib.request.Request(base + '/' + filename, method='HEAD')
    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 200
        assert int(response.headers['Content-Length']) > 0
print('HTTP/assets ready; browser storage and rendering remain separate checks.')
PY
}
wait_ready() {
	for ((attempt = 0; attempt < 45; attempt++)); do
		if ready 2>/dev/null; then return; fi
		[[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || break
		sleep 2
	done
	docker logs --tail 60 "$container" >&2
	return 1
}

case "$action" in
	status)
		docker inspect --format '{{.State.Status}} source={{index .Config.Labels "org.opencontainers.image.revision"}} image={{.Image}}' "$container"
		ready
		;;
	logs) docker logs --tail 100 "$container" ;;
	restart)
		exists && owned
		docker restart "$container" >/dev/null
		wait_ready
		;;
	reset)
		if exists; then owned; docker rm -f "$container" >/dev/null; fi
		echo 'Removed only the owned static web container. Images, evidence and browser data are preserved. Run install to start it again.'
		;;
	install)
		command -v "$python" >/dev/null
		harness_hash="$(cat "$script_dir/Dockerfile.web" "$script_dir/serve-web.py" "$script_dir/install-joplin.sh" | sha256sum | cut -c1-12)"
		image="joplin-web-e2e:${source_revision:0:12}-${harness_hash}"
		context="$state_dir/context-${source_revision}-${harness_hash}"
		if ! docker image inspect "$image" >/dev/null 2>&1; then
			mkdir -p "$context"
			git -C "$repo_dir" archive "$source_revision" | tar -xf - -C "$context"
			printf '.git\n**/node_modules\n.yarn/cache\n' > "$context/.dockerignore"
			cp "$script_dir/Dockerfile.web" "$context/Dockerfile.e2e"
			cp "$script_dir/serve-web.py" "$context/e2e-serve-web.py"
			docker build --build-arg "SOURCE_REVISION=$source_revision" -f "$context/Dockerfile.e2e" -t "$image" "$context"
		fi
		if exists; then
			owned
			[[ "$(docker inspect --format '{{.Config.Image}}' "$container")" == "$image" ]] || { echo 'Existing container has another revision. Use the documented reset hook first.' >&2; exit 1; }
			[[ "$(docker port "$container" 8088/tcp)" == "127.0.0.1:$port" ]] || { echo 'Existing port differs. Use the documented reset hook first.' >&2; exit 1; }
			docker start "$container" >/dev/null
		else
			docker run -d --name "$container" --label "joplin.e2e.owner=$UID" --publish "127.0.0.1:$port:8088" "$image" >/dev/null
		fi
		wait_ready
		docker image inspect --format '{{.Id}} {{json .RepoDigests}}' "$image"
		printf 'source=%s\nharness=%s\nurl=http://127.0.0.1:%s\n' "$source_revision" "$harness_hash" "$port"
		;;
	*) echo 'Usage: install-joplin.sh [install|status|logs|restart|reset]' >&2; exit 2 ;;
esac
