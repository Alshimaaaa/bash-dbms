#!/bin/bash
gui_select_from_table(){
    if ! gui_select_table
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

    args=()
    for c in "${columns[@]}"
    do
    	args+=(FALSE "$c")
    done
    selected_input=$(zenity --list --checklist --title="Select from $CURRENT_TABLE" --text="Tick column(s) that you want to view" --column="Select" --column="Column Name" "${args[@]}" --width=350 --height=350 --separator=",") || return
    
    if [[ -z "$selected_input" ]]
    then
    	zenity --error --text="You must select at least a column"
    	return
    fi
    IFS=',' read -r -a selected_columns <<< "$selected_input"
           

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
            zenity --error --text="Invalid column: $selected_col"
            return
        fi
    done




    choice=$(zenity --list --title="Select from $CURRENT_TABLE" --text="Choose" --column="Option" "Select all records" "Select with WHERE condition" --width=350 --height=350) || return

    where_index=-1

    if [[ "$choice" == "Select with WHERE condition" ]]
    then
        where_column=$(cut -d: -f1 "$tab_meta" | zenity --list --title="Select from $CURRENT_TABLE" --text="Choose WHERE column" --column="Column Name" --width=350 --height=350) || return 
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
            zenity --error --text="Invalid WHERE column!"
            return
        fi
        where_value=$(zenity --entry --title="Select from $CURRENT_TABLE" --text="Enter value to search for (where $where_column = ...) " --width=350) || return

    elif [[ "$choice" != "Select all records" ]]
    then
        zenity --error --text="Invalid choice!"
        return
    fi

    cols_out=()
    for selected_col in "${selected_columns[@]}"
    do
        cols_out+=(--column="$selected_col")
    done

    rows_out=()
    found=0

    while IFS= read -r row
    do
        IFS=: read -r -a values <<< "$row"

        if [[ $where_index -eq -1 || "${values[$where_index]}" == "$where_value" ]]
        then
            found=1

            for index in "${selected_indexes[@]}"
            do
                rows_out+=("${values[$index]}")
            done
        fi
    done < "$tab_data"

    if [[ $found -eq 0 ]]
    then
        zenity --info --text="No matching records found."
        return
    fi
    zenity --list --title="$CURRENT_TABLE" --text="RESULTS" "${cols_out[@]}" "${rows_out[@]}" --width=350 --height=350
}

