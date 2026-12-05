#!/bin/bash
# sql_select.sh - SELECT

sql_select(){
    local list="$1" name="$2" where="$3"
    local item i index_list=""
    local -a sel=()

    # Read table metadata
    load_table "$name" || return 1

    # Decide which columns to display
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

    # Parse WHERE before sending its values to AWK
    parse_where "$where" || return 1

    # Print the selected column names
    for i in "${sel[@]}"
    do
        printf "%-15s" "${COLS[$i]}"
        index_list+="$((i+1)),"
    done
    echo ""

    # Remove the last comma from the column indexes
    index_list="${index_list%,}"

    # AWK reads each row, checks WHERE, and prints selected fields
    awk -F: \
        -v indexes="$index_list" \
        -v wi="$((W_IDX+1))" \
        -v op="$W_OP" \
        -v value="$W_VAL" \
        -v type="$W_TYPE" '

        BEGIN{
            n = split(indexes, selected, ",")
            found = 0
        }

        {
            matched = 1

            if(wi > 0){

                if($wi == "NULL")
                    matched = 0

                else if(type == "int"){

                    if(op == "="  && ($wi+0) != (value+0)) matched = 0
                    if(op == "!=" && ($wi+0) == (value+0)) matched = 0
                    if(op == "<"  && ($wi+0) >= (value+0)) matched = 0
                    if(op == ">"  && ($wi+0) <= (value+0)) matched = 0
                    if(op == "<=" && ($wi+0) >  (value+0)) matched = 0
                    if(op == ">=" && ($wi+0) <  (value+0)) matched = 0
                }

                else{
                    field = $wi ""
                    wanted = value ""

                    if(op == "="  && field != wanted) matched = 0
                    if(op == "!=" && field == wanted) matched = 0
                    if(op == "<"  && field >= wanted) matched = 0
                    if(op == ">"  && field <= wanted) matched = 0
                    if(op == "<=" && field >  wanted) matched = 0
                    if(op == ">=" && field <  wanted) matched = 0
                }
            }

            if(matched == 1){

                for(i=1; i<=n; i++)
                    printf "%-15s", $(selected[i])

                printf "\n"
                found++
            }
        }

        END{
            if(found == 0)
                print "No matching records found."
            else
                print found " row(s)"
        }

    ' "$TAB_DATA"
}
