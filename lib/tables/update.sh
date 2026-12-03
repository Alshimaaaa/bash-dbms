#!/bin/bash
# update table set _ = _ where _ = _
update_table(){
	if ! select_table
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
	
	# where
	read -r -p "Do you want to update all records without a WHERE condition? (y = yes, anything else = no): " upd_all
	where_index=-1
	where_value=""
	if [[ "$upd_all" == "y" || "$upd_all" == "Y" ]]
	then
		read -r -p "Are you sure you want to update ALL records? (y = yes, anything else = no): " confirm

		if [[ "$confirm" != "y" && "$confirm" != "Y" ]]
		then
		    echo "Update operation cancelled."
		    return
		fi

	else	
		while true
		do
			read -r -p "Enter WHERE column (:q to cancel): " where_column
			if [[ "$where_column" == ":q" ]]
			then echo "Cancelled"
				return
			fi
	       		where_column="${where_column//[[:space:]]/}"
	       		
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
			    echo "Invalid column!"
			    continue
			fi
			break
		done
		
		read -r -p "Enter value to search for: " where_value
	fi
	
	# no of rows
	rows_no=0
	while IFS= read -r row
	do
		IFS=: read -r -a values <<< "$row"

		if [[ $where_index -eq -1 || "${values[$where_index]}" == "$where_value" ]]
		then
		    ((rows_no++))
		fi
	done < "$tab_data"
	
	if [[ $rows_no -gt 0 ]]
	then
		echo "$rows_no record(s) will get updated."
	else
		echo "No matching records found."
		return
	fi
	
	# set
	set_index=-1
	
	while true
	do
		read -r -p "Enter the column you want to update (:q to cancel): " set_column
		if [[ "$set_column" == ":q" ]]
		then echo "Cancelled"
			return
		fi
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
		    echo "Invalid column!"
		    continue
		fi
		break	
	done
	
	if [[ "${cols_pk[$set_index]}" == "PK" && "$rows_no" -gt 1 ]]
		then echo "This column has a primary key and can't set same pk for $rows_no records"
		return
	fi
	while true
	do
		read -r -p "Enter the new value for ${cols_name[$set_index]} (${cols_dt[$set_index]}), (:q to cancel): " set_value
		if [[ "$set_value" == ":q" ]]
		then echo "Cancelled"
			return
		elif [[ -z "$set_value" ]]
		then
			echo "Value can't be empty"
			continue
		fi
		if [[ "${cols_dt[$set_index]}" == "int" ]]
		then
			if [[ ! "$set_value" =~ ^-?[0-9]+$ ]]
				then echo "Invalid Integer"
				continue
			fi	
		fi
		if [[ "${cols_dt[$set_index]}" == "string" ]]
		then
			if [[ "$set_value" =~ : ]]
				then echo "Invalid String"
				continue
			fi	
		fi
		if [[ "${cols_pk[$set_index]}" == "PK" ]]
		then
			exist=$(cut -d: -f"$((set_index+1))" "$tab_data" | grep -xF -- "$set_value")		
			if [[  -n "$exist" ]]
			then echo "This column has a primary key and this pk already exist"
				continue
			fi

		fi
		break
	done
	
	> "$temp_file"
    	while IFS= read -r row
    	do
    		IFS=: read -r -a values <<< "$row"
		if [[ $where_index -eq -1 || "${values[$where_index]}" == "$where_value" ]]
		then
		    values[$set_index]="$set_value"
		    
		    updated_row=${values[0]}
		    for ((i=1; i< ${#values[@]}; i++))
		    do
		    	updated_row+=":${values[i]}"
		    done
		    
		    echo "$updated_row" >> "$temp_file"
		else
		    echo "$row" >> "$temp_file"
		fi

	done < "$tab_data"
	mv "$temp_file" "$tab_data"
	echo "$rows_no record(s) updated successfully."
}
	
	
	
	
	
	
		
	
	
	
		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
       		
