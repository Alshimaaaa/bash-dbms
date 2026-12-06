#!/bin/bash
gui_delete_from_table(){
    if ! gui_select_table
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

    choice=$(zenity --list --title="Delete from $CURRENT_TABLE" --text="Choose" --column="Option" "Delete all records" "Delete with WHERE  condition" --width=350 --height=350) || return

    where_index=-1

    if [[ "$choice" == "Delete all records" ]]
    then
        if ! zenity --question --title="Confirm" --text="Are you sure you want to delete ALL records?"
	then
		zenity --info --text="Delete operation cancelled."
		return 
        fi
	
    elif [[ "$choice" == "Delete with WHERE  condition" ]]
    then
    	where_column=$(cut -d: -f1 "$tab_meta" | zenity --list --title="Delete from $CURRENT_TABLE" --text="Choose WHERE column" --column="Column Name" --width=350 --height=350) || return 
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
            zenity --error --text="Invalid column!"
            return
        fi

        where_value=$(zenity --entry --title="Delete from $CURRENT_TABLE" --text="Enter value to delete (where $where_column = ...) " --width=350) || return

    else
        zenity --error --text="Invalid choice!"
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
        zenity --info --text="$deleted record(s) deleted successfully."
    else
        zenity --info --text="No matching records found."
    fi
}
