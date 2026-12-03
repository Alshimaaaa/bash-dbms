#!/bin/bash
select_from_table(){
    if ! select_table
    then
        return
    fi

    tab_meta="$CURRENT_DB/$CURRENT_TABLE.meta"
    tab_data="$CURRENT_DB/$CURRENT_TABLE.data"

    columns=()

    while IFS=: read -r col_name col_dt col_pk
    do
        columns+=("$col_name")
    done < "$tab_meta"

    read -r -p "Enter columns (separated by commas, or * for all): " selected_input

    case "$selected_input" in
        "*")
            selected_columns=("${columns[@]}")
            ;;
        *)
            IFS=',' read -r -a selected_columns <<< "$selected_input"
            ;;
    esac

    selected_indexes=()

    for selected_col in "${selected_columns[@]}"
    do
        selected_col="${selected_col//[[:space:]]/}"
        found=0

        for i in "${!columns[@]}"
        do
            if [[ "$selected_col" == "${columns[$i]}" ]]
            then
                selected_indexes+=("$i")
                found=1
                break
            fi
        done

        if [[ $found -eq 0 ]]
        then
            echo "Invalid column: $selected_col"
            return
        fi
    done

    read -r -p "Do you want to add a WHERE condition? (y/n): " choice

    where_index=-1

    if [[ "$choice" == "y" || "$choice" == "Y" ]]
    then
        read -r -p "Enter WHERE column: " where_column
        where_column="${where_column//[[:space:]]/}"

        for i in "${!columns[@]}"
        do
            if [[ "$where_column" == "${columns[$i]}" ]]
            then
                where_index=$i
                break
            fi
        done

        if [[ $where_index -eq -1 ]]
        then
            echo "Invalid WHERE column!"
            return
        fi

        read -r -p "Enter value to search for: " where_value

    elif [[ "$choice" != "n" && "$choice" != "N" ]]
    then
        echo "Invalid choice!"
        return
    fi

    for selected_col in "${selected_columns[@]}"
    do
        printf "%-15s" "$selected_col"
    done

    echo ""

    found=0

    while IFS= read -r row
    do
        IFS=: read -r -a values <<< "$row"

        if [[ $where_index -eq -1 || "${values[$where_index]}" == "$where_value" ]]
        then
            found=1

            for index in "${selected_indexes[@]}"
            do
                printf "%-15s" "${values[$index]}"
            done

            echo ""
        fi

    done < "$tab_data"

    if [[ $found -eq 0 ]]
    then
        echo "No matching records found."
    fi
}

