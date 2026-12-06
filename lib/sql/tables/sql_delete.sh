#!/bin/bash
# sql_delete.sh - DELETE

sql_delete(){
    local name="$1" where="$2"
    local temp_file count_file count status

    load_table "$name" || return 1
    parse_where "$where" || return 1

    # Create temporary files before changing the original data
    temp_file=$(mktemp "${TAB_DATA}.tmp.XXXXXX") || return 1
    count_file=$(mktemp "${TAB_DATA}.count.XXXXXX") || {
        rm -f "$temp_file"
        return 1
    }

    # AWK keeps rows that do not match WHERE
    awk -F: \
        -v count_file="$count_file" \
        -v wi="$((W_IDX+1))" \
        -v op="$W_OP" \
        -v value="$W_VAL" \
        -v type="$W_TYPE" '

        BEGIN{
            deleted = 0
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

            if(matched == 1)
                deleted++
            else
                print $0
        }

        END{
            print deleted > count_file
            close(count_file)
        }

    ' "$TAB_DATA" > "$temp_file"

    status=$?

    if [[ $status -ne 0 ]]
    then
        rm -f "$temp_file" "$count_file"
        err "Could not process DELETE statement"
        return 1
    fi

    if ! mv "$temp_file" "$TAB_DATA"
    then
        rm -f "$temp_file" "$count_file"
        err "Could not save deleted records"
        return 1
    fi

    read -r count < "$count_file"
    rm -f "$count_file"

    echo "Query OK, $count row(s) deleted"
}
