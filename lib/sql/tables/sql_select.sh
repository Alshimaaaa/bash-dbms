#!/bin/bash
# sql_select.sh - SELECT


sql_select(){
    local list="$1" name="$2" where="$3"
    local -a sel=()
    local item row i

    load_table "$name" || return 1

    if [[ "$list" == "*" ]]
    then
        for ((i=0; i<NCOL; i++))
        do
            sel+=("$i")
        done
    else
        split_csv "$list" || return 1
        for item in "${CSV_ITEMS[@]}"
        do
            if ! col_idx "$item"
            then
                err "Unknown column '$item'"
                return 1
            fi
            sel+=("$IDX")
        done
    fi

    parse_where "$where" || return 1
    load_rows

    HEAD=()
    for i in "${sel[@]}"
    do
        HEAD+=("${COLS[$i]}")
    done

    CELLS=()
    local count=0
    for row in "${ROWS[@]}"
    do
        split_row "$row"
        if row_matches
        then
            count=$((count+1))
            for i in "${sel[@]}"
            do
                CELLS+=("${F[$i]}")
            done
        fi
    done

    if [[ $count -eq 0 ]]
    then
        echo "No matching records found."
    else
        print_table
        echo "$count row(s)"
    fi
}
