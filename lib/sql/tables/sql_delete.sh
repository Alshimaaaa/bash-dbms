#!/bin/bash
# sql_delete.sh - DELETE


sql_delete(){
    local name="$1" where="$2"
    local row count=0

    load_table "$name" || return 1
    parse_where "$where" || return 1
    load_rows

    NEWROWS=()
    for row in "${ROWS[@]}"
    do
        split_row "$row"
        if row_matches
        then
            count=$((count+1))
        else
            NEWROWS+=("$row")
        fi
    done

    write_rows
    echo "Query OK, $count row(s) deleted"
}

