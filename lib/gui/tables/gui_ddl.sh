#!/bin/bash
gui_create_table(){
	
	name=$(zenity --entry --title="Create Table:" --text="Enter table name:" --width=350) || return
	if [[ -z "$name" ]]
	then
		zenity --error --text="Name can't be empty"
		return
	elif ! is_valid_name "$name"
	then
		zenity --error --text="Invalid table name"
		return
	elif [[ -f "$CURRENT_DB/$name.meta" ]]
	then
		zenity --error --text="Table already exists"
		return
	fi
	while true
	do
		att=$(zenity --entry --title="Create Table:" --text="Enter number of attributes:" --width=350) || return
		if ! [[ "$att" =~ ^0*[1-9][0-9]*$ ]]
		then 
			zenity --error --text="Invalid input" 
		else break
		fi
	done
	att=$((10#$att))
	
	is_pk=false
	declare -A arr
	meta_data=""
	for ((i=1;i<=$att;i++))
	do
		while true
		do	
			col=$(zenity --entry --title="Column $i:" --text="Enter column $i name:" --width=350) || return
			if [[ -z "$col" ]]
			then 
				zenity --error --text="Invalid input"
			elif ! is_valid_name "$col"
			then 
				zenity --error --text="Invalid column name"
			elif [[ -n "${arr[$col]}" ]]
			then
				zenity --error --text="Column already used"
			else
				arr[$col]=1
				break
			fi
		done
		while true
		do
			dt=$(zenity --list --title="Column $i dt:" --text="Data type for '$col':" --column="Type" "int" "string" --width=350 --height=350) || return
			if [[ "$dt" == "int" || "$dt" == "string" ]]
			then break
			else 
				zenity --error --text="Invalid data type"
			fi
		done
		col_pk=false
		if [[ "$is_pk" == false ]]
		then
			if zenity --question --title="Column $i pk" --text="Do you want '$col' to be PK?"
			then
				is_pk=true
				col_pk=true
			fi
		fi
		if [[ "$col_pk" == true ]]
		then
			meta_data+="$col:$dt:PK"$'\n' 
		else
			meta_data+="$col:$dt:"$'\n' 
		fi
	done
	touch "$CURRENT_DB/$name.data" "$CURRENT_DB/$name.meta"  
	echo -n "$meta_data" > "$CURRENT_DB/$name.meta"  
	zenity --info --text="Table Created Successfully"

} 

gui_list_tables(){
    if [[ -z "$(ls "$CURRENT_DB")" ]]
    then
        zenity --info --title="Tables" --text="No tables exist"
    else
	    ls -1 "$CURRENT_DB" | grep '\.meta$' | cut -d. -f1 | zenity --list --title="Tables" --text="Tables" --column="Table Name" --width=350 --height=350 > /dev/null
    fi
}

gui_drop_table(){
    if [[ -z "$CURRENT_DB" || ! -d "$CURRENT_DB" ]]
    then
        zenity --error --text="No database connected"
        return
    fi
    if [[ -z "$(ls "$CURRENT_DB" | grep '\.meta$')" ]]
    then
        zenity --info --text="No tables exist"
        return
    fi
    
    name=$(ls -1 "$CURRENT_DB" | grep '\.meta$' | cut -d. -f1 | zenity --list --title="Drop table" --text="Tables" --column="Table Name" --width=350 --height=350) || return
    if [[ -z "$name" ]]
    then
        zenity --error --text="You must select a table"
        return
    fi
    if zenity --question --title="Confirm" --text="Are you sure you want to drop table $name?"
    then
	rm "$CURRENT_DB/$name.meta" "$CURRENT_DB/$name.data"
    else return
    fi
    zenity --info --text="Table dropped successfully"
}










