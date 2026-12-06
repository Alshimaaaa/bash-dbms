
#!/bin/bash

select_from_sql() {

    local sql="$1"

    # Check that a database is connected
    if [[ -z "$CURRENT_DB" || ! -d "$CURRENT_DB" ]]; then
        echo "Error: No database connected!"
        return 1
    fi

    # Remove trailing semicolon and surrounding spaces
    sql="${sql%;}"
    sql="${sql#"${sql%%[![:space:]]*}"}"
    sql="${sql%"${sql##*[![:space:]]}"}"

    # Parse SELECT, FROM and optional WHERE
    if [[ ! "$sql" =~ ^[[:space:]]*[sS][eE][lL][eE][cC][tT][[:space:]]+(.+)[[:space:]]+[fF][rR][oO][mM][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)([[:space:]]+[wW][hH][eE][rR][eE][[:space:]]+(.+))?[[:space:]]*$ ]]
    then
        echo "Invalid SELECT statement!"
        return 1
    fi

    selected_input="${BASH_REMATCH[1]}"
    table_name="${BASH_REMATCH[2]}"
    where_clause="${BASH_REMATCH[4]}"

    # Get table files
    tab_meta="$CURRENT_DB/$table_name.meta"
    tab_data="$CURRENT_DB/$table_name.data"

    if [[ ! -f "$tab_meta" || ! -f "$tab_data" ]]; then
        echo "Table does not exist!"
        return 1
    fi

    # Read column names from metadata
    columns=()

    while IFS=: read -r col_name col_dt col_pk
    do
        columns+=("$col_name")
    done < "$tab_meta"

    if [[ ${#columns[@]} -eq 0 ]]; then
        echo "Table has no columns!"
        return 1
    fi

    # Determine selected columns
    selected_columns=()
    selected_indexes=()

    if [[ "$selected_input" == "*" ]]
    then
        selected_columns=("${columns[@]}")
    else
        IFS=',' read -r -a selected_columns <<< "$selected_input"
    fi

    # Validate selected columns
    for selected_col in "${selected_columns[@]}"
    do
        selected_col="${selected_col//[[:space:]]/}"
        found=0

        for i in "${!columns[@]}"
        do
            if [[ "$selected_col" == "${columns[$i]}" ]]
            then
                selected_indexes+=("$((i + 1))")
                found=1
                break
            fi
        done

        if [[ $found -eq 0 ]]
        then
            echo "Invalid column: $selected_col"
            return 1
        fi
    done

    # Prepare WHERE condition
    where_index=0
    where_value=""

    if [[ -n "$where_clause" ]]
    then
        if [[ "$where_clause" =~ ^[[:space:]]*([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]*=[[:space:]]*(.+)[[:space:]]*$ ]]
        then
            where_column="${BASH_REMATCH[1]}"
            where_value="${BASH_REMATCH[2]}"

            # Remove surrounding quotes
            if [[ "$where_value" == \'*\' ]]
            then
                where_value="${where_value:1:${#where_value}-2}"
            elif [[ "$where_value" == \"*\" ]]
            then
                where_value="${where_value:1:${#where_value}-2}"
            fi

        else
            echo "Invalid WHERE condition! Use column = value."
            return 1
        fi

        # Validate WHERE column
        for i in "${!columns[@]}"
        do
            if [[ "$where_column" == "${columns[$i]}" ]]
            then
                where_index=$((i + 1))
                break
            fi
        done

        if [[ $where_index -eq 0 ]]
        then
            echo "Invalid WHERE column: $where_column"
            return 1
        fi
    fi

    # Print selected column headers
    for selected_col in "${selected_columns[@]}"
    do
        selected_col="${selected_col//[[:space:]]/}"
        printf "%-15s" "$selected_col"
    done

    echo ""
    echo "------------------------------------------------------------"

    # Convert selected indexes into a comma-separated string
    index_list=$(IFS=,; echo "${selected_indexes[*]}")

    # AWK filters rows and prints selected fields
    awk -F: \
        -v wi="$where_index" \
        -v wv="$where_value" \
        -v indexes="$index_list" '

        BEGIN {
            n = split(indexes, selected, ",")
            found = 0
        }

        {
            if (wi == 0 || $(wi) == wv) {

                found = 1

                for (i = 1; i <= n; i++) {
                    printf "%-15s", $(selected[i])
                }

                printf "\n"
            }
        }

        END {
            if (!found)
                exit 3
        }

        ' "$tab_data"

    status=$?

    if [[ $status -eq 3 ]]
    then
        echo "No matching records found."
    elif [[ $status -ne 0 ]]
    then
        echo "Error while reading table data."
        return 1
    fi

    echo "------------------------------------------------------------"
}
