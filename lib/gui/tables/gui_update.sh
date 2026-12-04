#!/bin/bash
# update table set _ = _ , _ = _ where _ = _
gui_update_table(){
	if ! gui_select_table
		then return
	fi
	tab_meta="$CURRENT_DB/$CURRENT_TABLE.meta"
    	tab_data="$CURRENT_DB/$CURRENT_TABLE.data"
    	temp_file="$CURRENT_DB/$CURRENT_TABLE.tmp"
    	cols_name=()
    	cols_dt=()
    	cols_pk=()
	while IFS=: read -r col_name col_dt col_pk
	do
		cols_name+=("$col_name")
		cols_dt+=("$col_dt")
		cols_pk+=("$col_pk")
	done < "$tab_meta"
	
	# set
	set_indexes=()
	set_values=()
	is_pk_chosen=0
	while true
	do
	
	set_index=-1
	while true
	do
		set_column=$(cut -d: -f1 "$tab_meta" | zenity --list --title="Update $CURRENT_TABLE" --text="Choose the column you want to update" --column="Column Name" --width=350 --height=350) || return 

       		for i in "${!cols_name[@]}"
		do
		    if [[ "$set_column" == "${cols_name[$i]}" ]]
		    then
			set_index=$i
			break
		    fi
		done
		if [[ $set_index -eq -1 ]]
		then
		    zenity --error --text="Invalid column!"
		    continue
		fi
		
		is_chosen=0
		for x in "${set_indexes[@]}"
		do
			if [[ "$x" -eq "$set_index" ]]
			then
				is_chosen=1
				break
			fi
		done
		if [[ $is_chosen -eq 1 ]]
		then 
			zenity --error --text="Column $set_column is already chosen"
			set_index=-1
			continue
		fi
		break	
	done

	
	while true
	do
		set_value=$(zenity --entry --title="Update $CURRENT_TABLE" --text="Enter the new value for ${cols_name[$set_index]} (${cols_dt[$set_index]}) " --width=350) || return
		
		if [[ -z "$set_value" || "$set_value" == "NULL" ]]
		then
			if [[ "${cols_pk[$set_index]}" == "PK" ]]
				then zenity --error --text="Primary key can't be NULL"
				continue
			fi
			set_value="NULL"
			break
		fi
		
		if [[ "${cols_dt[$set_index]}" == "int" ]]
		then
			if [[ ! "$set_value" =~ ^-?[0-9]+$ ]]
				then zenity --error --text="Invalid Integer"
				continue
			fi
		fi
		if [[ "${cols_dt[$set_index]}" == "string" ]]
		then
			if [[ "$set_value" =~ : ]]
				then zenity --error --text="Invalid String"
				continue
			fi	
		fi
		if [[ "${cols_pk[$set_index]}" == "PK" ]]
		then
			exist=$(cut -d: -f"$((set_index+1))" "$tab_data" | grep -xF -- "$set_value")		
			if [[  -n "$exist" ]]
			then zenity --error --text="This column ${cols_name[$set_index]} has a primary key and this pk already exist"
				continue
			fi

		fi
		break
	done
	if [[ "${cols_pk[$set_index]}" == "PK" ]]
	then
		is_pk_chosen=1
	fi
	set_indexes+=("$set_index")
	set_values+=("$set_value")
	
	if [[ ${#set_indexes[@]} -eq ${#cols_name[@]} ]]
	then break
	fi
	
	if zenity --question --title="Confirm" --text="Update another column?"
	then continue
	else break
	fi
	done
	
	
	# where
	where_index=-1
	where_value=""
	upd_all=$(zenity --list --title="Update $CURRENT_TABLE" --text="Choose" --column="Option" "Update all records" "Records with WHERE condition" --width=350 --height=350) || return
	if [[ "$upd_all" == "Update all records" ]]
	then
		if ! zenity --question --title="Confirm" --text="Are you sure you want to update ALL records?"
		then
		    zenity --info --text="Update operation cancelled."
		    return
		fi
		
	elif [[ "$upd_all" == "Records with WHERE condition" ]]	
	then
		while true
		do
			where_column=$(cut -d: -f1 "$tab_meta" | zenity --list --title="Update $CURRENT_TABLE" --text="Choose WHERE column" --column="Column Name" --width=350 --height=350) || return 

	       		for i in "${!cols_name[@]}"
			do
			    if [[ "$where_column" == "${cols_name[$i]}" ]]
			    then
				where_index=$i
				break
			    fi
			done

			if [[ $where_index -eq -1 ]]
			then
			    zenity --error --text="Invalid column!"
			    continue
			fi
			break
		done
		while true
		do
			where_value=$(zenity --entry --title="Update $CURRENT_TABLE" --text="Enter value to search for (where $where_column = ...) " --width=350) || return
			if [[ -z "$where_value" ]]
			then
				zenity --error --text="Value can't be empty"
				continue
			fi
			break
		done
	else
		zenity --error --text="Invalid Choice!"
		return	
	fi
	
	> "$temp_file"
	rows_no=0
    	while IFS= read -r row
    	do
    		IFS=: read -r -a values <<< "$row"
		if [[ $where_index -eq -1 || "${values[$where_index]}" == "$where_value" ]]
		then
			((rows_no++))
			for x in "${!set_indexes[@]}"
			do
				values[${set_indexes[$x]}]="${set_values[$x]}"
			done
			updated_row=${values[0]}
			for ((i=1; i< ${#values[@]}; i++))
			do
				updated_row+=":${values[$i]}"
			done
			echo "$updated_row" >> "$temp_file"
		else
				echo "$row" >> "$temp_file"
		fi

	done < "$tab_data"
	
	
	if [[ $rows_no -eq 0 ]]
	then 
		rm -f "$temp_file"
		zenity --info --text="No matching records found."
		return
	elif [[ $is_pk_chosen -eq 1 && $rows_no -gt 1 ]]
	then
		zenity --error --text="This column has a primary key and can't set same pk for $rows_no records"
		rm -f "$temp_file"
		return
	fi
	
	mv "$temp_file" "$tab_data"
	zenity --info --text="$rows_no record(s) updated successfully."
}
	

	
	
	
	
		
	
	
	
		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
