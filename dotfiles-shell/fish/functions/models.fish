function models --description 'Levantar, bajar o ver el servidor local de modelos'
    set -l accion $argv[1]
    if test -z "$accion"
        set accion (printf '%s\n' \
            'subir   Levantar el servidor (Strata o llama.cpp)' \
            'bajar   Parar el servidor y liberar RAM y VRAM' \
            'reiniciar   Relanzar el preset (aplica run-defaults.json)' \
            'ver     Qué está sirviendo y cuánta memoria usa' \
            | fzf --height=8 --reverse --prompt='modelos > ')
        or return 1
        set accion (string split -f1 ' ' -- $accion)
    end

    switch $accion
        case subir levantar arrancar up start
            _models_subir
        case bajar parar stop down
            _models_bajar
        case reiniciar relanzar restart
            _models_reiniciar
        case ver estado status
            _models_ver
        case '*'
            printf '%s\n' 'uso: models [subir|bajar|reiniciar|ver]' >&2
            return 1
    end
end

function _models_subir --description 'Levantar el servidor en el puerto 8090'
    if ss -ltn 2>/dev/null | string match -q '*:8090 *'
        echo 'ya hay algo escuchando en el 8090 (usá: models bajar)' >&2
        return 1
    end

    set -l opciones
    for f in $HOME/.config/strata/launch-presets/*.json
        test -f $f; or continue
        set -a opciones 'Strata · '(jq -r .name $f)
    end
    set -a opciones 'llama.cpp · presets.ini'

    set -l sel (printf '%s\n' $opciones | fzf --height=10 --reverse --prompt='arrancar > ')
    test -z "$sel"; and return 1

    if string match -q 'Strata · *' -- $sel
        set -l preset (string replace 'Strata · ' '' -- $sel)
        echo "Arrancando Strata: $preset (256K, 8090)..."
        strata launch --preset "$preset" --no-tui --yes
        and curl -sf -m 5 http://127.0.0.1:8090/v1/models | jq -r '.data[] | "  " + .id + "   " + (.status.value // "?")'
        return
    end

    if systemctl --user list-unit-files llama-server.service 2>/dev/null | string match -q 'llama-server.service*'
        systemctl --user start llama-server
        and echo 'llama.cpp escuchando en http://127.0.0.1:8090'
        and echo 'log: journalctl --user -u llama-server -f'
        return
    end

    nohup $HOME/.local/bin/llama serve --models-dir $HOME/.models \
        --models-preset $HOME/.models/presets.ini --port 8090 \
        --models-max 1 --sleep-idle-seconds 120 >/tmp/llama-serve.log 2>&1 &
    set -l pid $last_pid
    sleep 2
    if kill -0 $pid 2>/dev/null
        echo 'llama.cpp escuchando en http://127.0.0.1:8090 (log: /tmp/llama-serve.log)'
    else
        echo 'llama.cpp se cayó; mirá /tmp/llama-serve.log' >&2
        return 1
    end
end

# Strata corre como `python -m strata_control.runtime --host launch-<preset>`
# más `python -m serve.server --engine strata`.
set -g _models_strata_pat 'strata_control\.runtime|serve\.server --engine strata'

function _models_strata_vivo
    pgrep -f $_models_strata_pat >/dev/null
end

function _models_preset_activo --description 'Nombre del preset de Strata que está corriendo'
    set -l stem (pgrep -af 'strata_control\.runtime' | string match -r -g -- '--host launch-(\S+)' | head -1)
    test -n "$stem"; or return 1
    set -l f $HOME/.config/strata/launch-presets/$stem.json
    test -f $f; or return 1
    jq -r .name $f
end

function _models_esperar_loaded --description 'Esperar hasta 10 min a que el modelo quede loaded'
    for i in (seq 300)
        set -l st (curl -sf -m 2 http://127.0.0.1:8090/v1/models | jq -r '.data[0].status.value // empty' 2>/dev/null)
        if test "$st" = loaded
            return 0
        else if test "$st" = unloaded
            # Strata carga el modelo con el primer pedido.
            curl -sf -m 600 http://127.0.0.1:8090/v1/chat/completions -H 'Content-Type: application/json' \
                -d '{"model":"'(curl -sf -m 2 http://127.0.0.1:8090/v1/models | jq -r '.data[0].id')'","messages":[{"role":"user","content":"hi"}],"max_tokens":1}' >/dev/null
        end
        sleep 2
    end
    return 1
end

function _models_reiniciar --description 'Relanzar el servidor para aplicar la configuración'
    if _models_strata_vivo
        set -l preset (_models_preset_activo)
        if test -z "$preset"
            echo 'Strata está corriendo pero no sé qué preset es; usá: models bajar y models subir' >&2
            return 1
        end
        echo "Relanzando Strata: $preset..."
        strata launch --preset "$preset" --stop 2>&1 | tail -1
        strata launch --preset "$preset" --no-tui --yes >/dev/null; or return 1
        if _models_esperar_loaded
            set -l stem (pgrep -af 'strata_control\.runtime' | string match -r -g -- '--host launch-(\S+)' | head -1)
            set -l idle (jq -r '.idle_unload_s // "?"' $HOME/.local/state/strata/launch/$stem.json 2>/dev/null)
            echo "  listo: modelo loaded · idle_unload_s = $idle (0 = nunca se descarga)"
            echo '  si Pi no ve el modelo, reiniciá Pi'
        else
            echo '  el modelo no quedó loaded; mirá: strata logs --follow' >&2
            return 1
        end
        return
    end

    if systemctl --user is-active -q llama-server 2>/dev/null
        systemctl --user restart llama-server; and echo 'llama.cpp reiniciado'
        return
    end
    if pgrep -f "$HOME/.local/bin/llama serve" >/dev/null
        _models_bajar >/dev/null
        _models_subir
        return
    end
    echo 'no hay nada corriendo (usá: models subir)' >&2
    return 1
end

function _models_bajar --description 'Parar el servidor y liberar memoria'
    if command -v strata >/dev/null 2>&1; and _models_strata_vivo
        set -l preset (_models_preset_activo)
        if test -n "$preset"
            strata launch --preset "$preset" --stop 2>&1 | tail -1
        else
            strata launch --stop 2>&1 | tail -1
        end
    end
    systemctl --user stop llama-server 2>/dev/null
    pkill -f "$HOME/.local/bin/llama serve" 2>/dev/null
    sleep 1
    echo
    echo '── Memoria ahora ──────────────────────────'
    rocm-smi --showmeminfo vram 2>/dev/null | grep 'VRAM Total Used' | head -1 | awk '{printf "  VRAM usada: %.1f GB\n", $NF/1073741824}'
    free -h | awk '/^Mem:/ {print "  RAM usada:  " $3 " de " $2}'
    if pgrep -f "$_models_strata_pat|llama serve" >/dev/null
        echo '  (ojo: algo sigue vivo)'
    else
        echo '  nada corriendo'
    end
end

function _models_ver --description 'Qué está sirviendo y cuánta memoria usa'
    echo '── Sirviendo en 127.0.0.1:8090 ────────────'
    set -l up (curl -sf -m 2 http://127.0.0.1:8090/v1/models | jq -r '.data[] | "  " + .id + "   " + (.status.value // "?")' 2>/dev/null)
    if test -n "$up"
        echo $up
    else
        echo '  nada'
    end

    echo
    echo '── Presets de Strata ──────────────────────'
    set -l n 0
    for f in $HOME/.config/strata/launch-presets/*.json
        test -f $f; or continue
        set n (math $n + 1)
        jq -r '"  " + .name + "   [" + (.family // "?") + "/" + (.model // "?") + "]  ctx " + ((.context // 0) | tostring)' $f
    end
    test $n -eq 0; and echo '  ninguno'

    echo
    echo '── Presets de llama.cpp ───────────────────'
    if test -f $HOME/.models/presets.ini
        grep -E '^\[[^]]+\]' $HOME/.models/presets.ini | tr -d '[]' | grep -v '^\*$' | string replace -r '^' '  '
    else
        echo '  ninguno'
    end

    echo
    echo '── Memoria ────────────────────────────────'
    rocm-smi --showmeminfo vram 2>/dev/null | grep 'VRAM Total Used' | head -1 | awk '{printf "  VRAM usada: %.1f GB\n", $NF/1073741824}'
    free -h | awk '/^Mem:/ {print "  RAM usada:  " $3 " de " $2}'
end
