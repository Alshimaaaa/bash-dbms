#!/bin/bash
delete_from_table(){
    if ! select_table
    then
        return
    fi

    tab_meta="$CURRENT_DB/$CURRENT_TABLE.meta"
    tab_data="$CURRENT_DB/$CURRENT_TABLE.data"
    temp_file="$CURRENT_DB/$CURRENT_TABLE.tmp"

    columns=()

    while IFS=: read -r col_name col_dt col_pk
    do
        columns+=("$col_name")
    done < "$tab_meta"

    read -r -p "Do you want to delete all records without a WHERE condition? (y/n): " choice

    where_index=-1

    if [[ "$choice" == "y" || "$choice" == "Y" ]]
    then
        read -r -p "Are you sure you want to delete ALL records? (y/n): " confirm

        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]
        then
            echo "Delete operation cancelled."
            return
        fi

    elif [[ "$choice" == "n" || "$choice" == "N" ]]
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
            echo "Invalid column!"
            return
        fi

        read -r -p "Enter value to delete: " where_value

    else
        echo "Invalid choice!"
        return
    fi

    > "$temp_file"

    deleted=0

    while IFS= read -r row
    do
        IFS=: read -r -a values <<< "$row"

        if [[ $where_index -eq -1 || "${values[$where_index]}" == "$where_value" ]]
        then
            ((deleted++))
        else
            echo "$row" >> "$temp_file"
        fi

    done < "$tab_data"

    mv "$temp_file" "$tab_data"

    if [[ $deleted -gt 0 ]]
    then
        echo "$deleted record(s) deleted successfully."
    else
        echo "No matching records found."
    fi
}
