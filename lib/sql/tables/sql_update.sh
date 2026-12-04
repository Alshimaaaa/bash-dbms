#!/bin/bash
# sql_update.sh - UPDATE


sql_update(){
    local name="$1" setstr="$2" where="$3"
    local -a set_idx=() set_val=()
    local item row i k count=0

    load_table "$name" || return 1

    split_csv "$setstr" || return 1
    for item in "${CSV_ITEMS[@]}"
    do
        if ! match "$item" "^($NAME_RE)[[:space:]]*=[[:space:]]*(.+)\$"
        then
            err "Invalid assignment: $item  (use column = value)"
            return 1
        fi
        if ! col_idx "${M[1]}"
        then
            err "Unknown column '${M[1]}'"
            return 1
        fi
        local ci=$IDX
        parse_value "$(trim "${M[2]}")"
        check_value "$ci" || return 1
        set_idx+=("$ci")
        set_val+=("$VAL")
    done

    parse_where "$where" || return 1
    load_rows

    NEWROWS=()
    for row in "${ROWS[@]}"
    do
        split_row "$row"
        if row_matches
        then
            count=$((count+1))
            for k in "${!set_idx[@]}"
            do
                F[${set_idx[$k]}]="${set_val[$k]}"
            done
        fi
        NEWROWS+=("$(join_row)")
    done

    # the primary key must still be unique after the update
    if [[ $PKI -ge 0 ]]
    then
        local touches=0
        for k in "${set_idx[@]}"
        do
            [[ "$k" == "$PKI" ]] && touches=1
        done
        if [[ $touches -eq 1 && $count -gt 0 ]]
        then
            local -A seen=()
            for row in "${NEWROWS[@]}"
            do
                split_row "$row"
                if [[ -n "${seen[${F[$PKI]}]+x}" ]]
                then
                    err "Duplicate primary key '${F[$PKI]}' - nothing was changed"
                    return 1
                fi
                seen[${F[$PKI]}]=1
            done
        fi
    fi

    write_rows
    echo "Query OK, $count row(s) updated"
}
