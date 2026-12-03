#!/bin/bash
insert_into_table(){
	if ! select_table
		then return
	fi
	tab_meta="$CURRENT_DB/$CURRENT_TABLE.meta" 
	tab_data="$CURRENT_DB/$CURRENT_TABLE.data"
	col_data=""
	col_num=0
	cols_count=$(cat "$tab_meta" | wc -l)
	for column in $(cat "$tab_meta")
	do
		col_num=$((col_num+1))
		col_name=$(echo "$column" | cut -d: -f1)
		col_dt=$(echo "$column" | cut -d: -f2)
		col_pk=$(echo "$column" | cut -d: -f3)
		while true
		do
			if [[ "$col_pk" == "PK" ]]
			then
				read -rp "Enter $col_name ($col_dt) $col_pk value, (:q to cancel): " input
			else
				read -rp "Enter $col_name ($col_dt) value, (:q to cancel): " input
			fi
			if [[ "$input" == ":q" ]]
			then 
				echo "Cancelled"
				return
			elif [[ -z "$input" || "$input" == "NULL" ]]
			then
				if [[ "$col_pk" == "PK" ]]
					then echo "Primary key can't be NULL"
					continue
				fi
				input="NULL"
				break
			fi
			if [[ "$col_dt" == "int" ]]
			then
				if [[ ! "$input" =~ ^-?[0-9]+$ ]]
					then echo "Invalid Integer"
					continue
				fi	
			fi
			if [[ "$col_dt" == "string" ]] # sure??
			then
				if [[ "$input" =~ : ]]
					then echo "Invalid String"
					continue
				fi	
			fi
			
			if [[ "$col_pk" == "PK" ]]
			then
				exist=$(cut -d: -f"$col_num" "$tab_data" | grep -xF -- "$input")		
				
				if [[  -n "$exist" ]]
					then echo "This pk already exist"
					continue
				fi
			fi
			break
		done
		if [[ "$cols_count" == "$col_num" ]]
			then col_data+="$input"
		else col_data+="$input:"
		fi
		
	done
	echo "$col_data" >> "$tab_data"
	echo "Row Inserted Successfully"
}
