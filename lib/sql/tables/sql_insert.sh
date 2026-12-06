#!/bin/bash
# sql_insert.sh - INSERT INTO

sql_insert(){
    local name="$1" collist="$2" vallist="$3"
    local -a vals=() map=()
    local i k item status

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

    # Start with NULL in every column
    F=()
    for ((i=0; i<NCOL; i++))
    do
        F+=("NULL")
    done

    # Validate values and put them in their column positions
    for k in "${!map[@]}"
    do
        parse_value "${vals[$k]}"
        check_value "${map[$k]}" || return 1
        F[${map[$k]}]="$VAL"
    done

    # AWK checks that the primary key does not already exist
    if [[ $PKI -ge 0 ]]
    then
        if [[ "${F[$PKI]}" == "NULL" ]]
        then
            err "Primary key '${COLS[$PKI]}' can't be NULL"
            return 1
        fi

        awk -F: \
            -v pk="$((PKI+1))" \
            -v new_value="${F[$PKI]}" '

            {
                if($pk == new_value)
                    found = 1
            }

            END{
                if(found == 1)
                    exit 1
            }

        ' "$TAB_DATA"

        status=$?

        if [[ $status -eq 1 ]]
        then
            err "Duplicate primary key '${F[$PKI]}' in column '${COLS[$PKI]}'"
            return 1
        elif [[ $status -ne 0 ]]
        then
            err "Could not check the primary key"
            return 1
        fi
    fi

    # Append the new row
    join_row >> "$TAB_DATA"
    echo >> "$TAB_DATA"

    echo "Query OK, 1 row inserted"
}

