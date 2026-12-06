#!/bin/bash
# sql_update.sh - UPDATE

sql_update(){
    local name="$1" setstr="$2" where="$3"
    local item k ci status count
    local temp_file set_file count_file
    local -a set_idx=() set_val=()

    load_table "$name" || return 1

    # Read and validate SET assignments
    split_csv "$setstr" || return 1

    for item in "${CSV_ITEMS[@]}"
    do
        if ! match "$item" "^($NAME_RE)[[:space:]]*=[[:space:]]*(.+)\$"
        then
            err "Invalid assignment: $item (use column = value)"
            return 1
        fi

        if ! col_idx "${M[1]}"
        then
            err "Unknown column '${M[1]}'"
            return 1
        fi

        ci=$IDX

        # Do not allow the same column to be assigned twice
        for k in "${set_idx[@]}"
        do
            if [[ "$k" == "$ci" ]]
            then
                err "Column '${M[1]}' is assigned more than once"
                return 1
            fi
        done

        parse_value "$(trim "${M[2]}")"
        check_value "$ci" || return 1

        set_idx+=("$ci")
        set_val+=("$VAL")
    done

    # Parse the WHERE condition
    parse_where "$where" || return 1

    # Create temporary files in the same directory as the table
    temp_file=$(mktemp "${TAB_DATA}.tmp.XXXXXX") || return 1
    set_file=$(mktemp "${TAB_DATA}.set.XXXXXX") || {
        rm -f "$temp_file"
        return 1
    }
    count_file=$(mktemp "${TAB_DATA}.count.XXXXXX") || {
        rm -f "$temp_file" "$set_file"
        return 1
    }

    # Give AWK the column indexes and new values
    for k in "${!set_idx[@]}"
    do
        printf '%s:%s\n' "$((set_idx[$k]+1))" "${set_val[$k]}" >> "$set_file"
    done

    # AWK updates matching rows and checks primary-key uniqueness
    awk -F: -v OFS=: \
        -v set_file="$set_file" \
        -v count_file="$count_file" \
        -v wi="$((W_IDX+1))" \
        -v op="$W_OP" \
        -v value="$W_VAL" \
        -v type="$W_TYPE" \
        -v pki="$((PKI+1))" '

        BEGIN{
            set_count = 0

            while((getline line < set_file) > 0){
                split(line, part, ":")
                set_count++
                set_index[set_count] = part[1]
                set_value[set_count] = part[2]
            }

            close(set_file)
            updated = 0
            duplicate = 0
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
                for(i=1; i<=set_count; i++)
                    $(set_index[i]) = set_value[i]
                updated++
            }

            # Check the primary key after the changes
            if(pki > 0){
                if(seen[$pki] == 1)
                    duplicate = 1
                seen[$pki] = 1
            }

            print $0
        }

        END{
            if(duplicate == 1){
                print "ERROR: Duplicate primary key. No changes were saved." > "/dev/stderr"
                exit 1
            }

            print updated > count_file
            close(count_file)
        }

    ' "$TAB_DATA" > "$temp_file"

    status=$?

    if [[ $status -ne 0 ]]
    then
        rm -f "$temp_file" "$set_file" "$count_file"
        return 1
    fi

    if ! mv "$temp_file" "$TAB_DATA"
    then
        err "Could not save updated records"
        rm -f "$temp_file" "$set_file" "$count_file"
        return 1
    fi

    read -r count < "$count_file"
    rm -f "$set_file" "$count_file"

    echo "Query OK, $count row(s) updated"
}

