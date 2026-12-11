#!/bin/bash
set -eu
script="$(cd "$(dirname "$0")/.." && pwd)/aif2mp3.sh"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cd "$scratch"
ffmpeg -nostdin -v error -f lavfi -i sine=duration=0.1 -c:a pcm_s16be sample.aif
cp sample.aif conflict.aif
cp sample.aif 'two words.aif'
printf 'prior bytes' > conflict.mp3
if bash "$script"; then
    echo 'Expected a nonzero status for the output collision' >&2
    exit 1
fi
[[ "$(cat conflict.mp3)" == 'prior bytes' ]]
[[ -s conflict.aif && ! -e sample.aif && ! -e 'two words.aif' ]]
ffmpeg -nostdin -v error -xerror -i sample.mp3 -f null -
ffmpeg -nostdin -v error -xerror -i 'two words.mp3' -f null -
mkdir fake failure
cat > fake/ffmpeg <<'STUB'
#!/bin/bash
printf 'incomplete' > "${!#}"
exit 1
STUB
chmod +x fake/ffmpeg
cp conflict.aif failure/partial.aif
cd failure
if PATH="$scratch/fake:$PATH" bash "$script"; then
    echo 'Expected a nonzero status for the encoder failure' >&2
    exit 1
fi
cmp partial.aif ../conflict.aif
[[ ! -e partial.mp3 && -z "$(find . -name '.aif2mp3.*' -print)" ]]

mkdir ../invalid ../race
cp ../conflict.aif ../invalid/invalid.aif
cp ../conflict.aif ../race/race.aif
cat > ../fake/ffmpeg <<'STUB'
#!/bin/bash
if [[ "${!#}" == '-' ]]; then
    if [[ "$PWD" == */race ]]; then
        printf 'racing destination' > race.mp3
        exit 0
    fi
    exit 1
fi
printf 'stub output' > "${!#}"
STUB
for scenario in invalid race; do
    cd "$scratch/$scenario"
    if PATH="$scratch/fake:$PATH" bash "$script"; then
        echo "Expected a nonzero status in $scenario" >&2
        exit 1
    fi
    cmp "$scenario.aif" ../conflict.aif
    [[ -z "$(find . -name '.aif2mp3.*' -print)" ]]
done
[[ ! -e ../invalid/invalid.mp3 && "$(cat race.mp3)" == 'racing destination' ]]
