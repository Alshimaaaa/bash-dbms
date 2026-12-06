#!/bin/bash
# sql_ddl.sh - CREATE TABLE, DROP TABLE, SHOW TABLES, DESCRIBE


sql_create_table(){
    local name="$1" defs="$2"
    local cname ctype rest def pk_col="" i

    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi
    if ! is_valid_name "$name"
    then
        err "Invalid table name"
        return 1
    fi
    if [[ -f "$CURRENT_DB/$name.meta" ]]
    then
        err "Table '$name' already exists"
        return 1
    fi

    split_csv "$defs" || return 1

    local -a c_names=() c_types=() c_pk=()
    for def in "${CSV_ITEMS[@]}"
    do
        if [[ -z "$def" ]]
        then
            err "Empty column definition"
            return 1
        fi

        # table level:  PRIMARY KEY (col)
        if match "$def" "^PRIMARY[[:space:]]+KEY[[:space:]]*\\(($NAME_RE)\\)\$"
        then
            if [[ -n "$pk_col" ]]
            then
                err "Only one primary key is allowed"
                return 1
            fi
            pk_col="${M[1]}"
            continue
        fi

        # column level:  name type [PRIMARY KEY]
        if ! match "$def" "^($NAME_RE)[[:space:]]+([A-Za-z]+)(\\([0-9 ]*\\))?([[:space:]]+(.*))?\$"
        then
            err "Invalid column definition: $def"
            return 1
        fi
        cname="${M[1]}"
        ctype="${M[2],,}"
        rest="$(trim "${M[5]}")"

        case "$ctype" in
            int|integer)               ctype="int" ;;
            string|text|varchar|char)  ctype="string" ;;
            *)
                err "Unsupported data type '$ctype' (use int or string)"
                return 1
                ;;
        esac

        for i in "${!c_names[@]}"
        do
            if [[ "${c_names[$i],,}" == "${cname,,}" ]]
            then
                err "Column '$cname' is used twice"
                return 1
            fi
        done

        local is_pk=""
        if [[ -n "$rest" ]]
        then
            if match "$rest" '^PRIMARY[[:space:]]+KEY$'
            then
                is_pk="PK"
                if [[ -n "$pk_col" ]]
                then
                    err "Only one primary key is allowed"
                    return 1
                fi
                pk_col="$cname"
            else
                err "Unsupported option '$rest' (only PRIMARY KEY is supported)"
                return 1
            fi
        fi

        c_names+=("$cname")
        c_types+=("$ctype")
        c_pk+=("$is_pk")
    done

    if [[ ${#c_names[@]} -eq 0 ]]
    then
        err "A table needs at least one column"
        return 1
    fi

    # resolve  PRIMARY KEY (col)  written as a separate item
    local meta="" found=0
    for i in "${!c_names[@]}"
    do
        if [[ "${c_names[$i],,}" == "${pk_col,,}" && -n "$pk_col" ]]
        then
            c_pk[$i]="PK"
            found=1
        fi
        meta+="${c_names[$i]}:${c_types[$i]}:${c_pk[$i]}"$'\n'
    done
    if [[ -n "$pk_col" && $found -eq 0 ]]
    then
        err "Primary key column '$pk_col' is not defined"
        return 1
    fi

    # Write metadata to a temporary file first
    local temp_meta="$CURRENT_DB/$name.meta.tmp.$$"
    printf '%s' "$meta" > "$temp_meta"

    # AWK checks the metadata before the table is created
    awk -F: '
        BEGIN{
            count = 0
            pk_count = 0
            error = 0
        }

        {
            if(NF < 2 || NF > 3)
                error = 1

            if($1 == "" || ($2 != "int" && $2 != "string"))
                error = 1

            for(i=1; i<=count; i++){
                if(tolower(names[i]) == tolower($1))
                    error = 1
            }

            count++
            names[count] = $1

            if($3 == "PK")
                pk_count++
            else if($3 != "")
                error = 1
        }

        END{
            if(count == 0 || pk_count > 1)
                error = 1

            if(error == 1)
                exit 1
        }

    ' "$temp_meta"

    if [[ $? -ne 0 ]]
    then
        rm -f "$temp_meta"
        err "Invalid table metadata"
        return 1
    fi

    mv "$temp_meta" "$CURRENT_DB/$name.meta" || return 1
    : > "$CURRENT_DB/$name.data"
    echo "Query OK, table '$name' created"
}

sql_drop_table(){
    local name="$1"
    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi
    if [[ ! -f "$CURRENT_DB/$name.meta" ]]
    then
        err "Table '$name' doesn't exist"
        return 1
    fi
    rm -f "$CURRENT_DB/$name.meta" "$CURRENT_DB/$name.data"
    echo "Query OK, table '$name' dropped"
}

sql_show_tables(){
    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi

    local files=("$CURRENT_DB"/*.meta)

    if [[ ! -e "${files[0]}" ]]
    then
        echo "No tables exist"
        return 0
    fi

    # AWK gets the table name from each metadata filename
    printf '%s\n' "${files[@]}" | awk -F/ '
        BEGIN{
            printf "%-25s\n", "Tables_in_database"
            print "-------------------------"
        }
        {
            name = $NF
            gsub(/\.meta$/, "", name)
            printf "%-25s\n", name
        }
    '
}

sql_describe(){
    local name="$1"

    load_table "$name" || return 1

    # AWK reads the metadata and displays column information
    awk -F: '
        BEGIN{
            printf "%-15s %-15s %-10s\n", "Column", "Type", "Key"
            print "----------------------------------------"
        }
        {
            printf "%-15s %-15s %-10s\n", $1, $2, $3
        }
    ' "$CURRENT_DB/$name.meta"
}
