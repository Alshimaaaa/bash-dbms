#!/bin/bash
# sql_insert.sh - INSERT INTO


sql_insert(){
    local name="$1" collist="$2" vallist="$3"
    local -a vals=() map=()
    local i k item

    load_table "$name" || return 1

    split_csv "$vallist" || return 1
    vals=("${CSV_ITEMS[@]}")

    if [[ -n "$collist" ]]
    then
        split_csv "$collist" || return 1
        if [[ ${#CSV_ITEMS[@]} -ne ${#vals[@]} ]]
        then
            err "Column count (${#CSV_ITEMS[@]}) doesn't match value count (${#vals[@]})"
            return 1
        fi
        for item in "${CSV_ITEMS[@]}"
        do
            if ! col_idx "$item"
            then
                err "Unknown column '$item'"
                return 1
            fi
            for k in "${map[@]}"
            do
                if [[ "$k" == "$IDX" ]]
                then
                    err "Column '$item' is listed twice"
                    return 1
                fi
            done
            map+=("$IDX")
        done
    else
        if [[ ${#vals[@]} -ne $NCOL ]]
        then
            err "Table '$name' has $NCOL columns but ${#vals[@]} values were given"
            return 1
        fi
        for ((i=0; i<NCOL; i++))
        do
            map+=("$i")
        done
    fi

    F=()
    for ((i=0; i<NCOL; i++))
    do
        F+=("NULL")
    done

    for k in "${!map[@]}"
    do
        parse_value "${vals[$k]}"
        check_value "${map[$k]}" || return 1
        F[${map[$k]}]="$VAL"
    done

    if [[ $PKI -ge 0 ]]
    then
        if [[ "${F[$PKI]}" == "NULL" ]]
        then
            err "Primary key '${COLS[$PKI]}' can't be NULL"
            return 1
        fi
        local -a new_row=("${F[@]}")
        load_rows
        local row
        for row in "${ROWS[@]}"
        do
            split_row "$row"
            if [[ "${F[$PKI]}" == "${new_row[$PKI]}" ]]
            then
                err "Duplicate primary key '${new_row[$PKI]}' in column '${COLS[$PKI]}'"
                return 1
            fi
        done
        F=("${new_row[@]}")
    fi

    join_row >> "$TAB_DATA"
    echo >> "$TAB_DATA"
    echo "Query OK, 1 row inserted"
}
