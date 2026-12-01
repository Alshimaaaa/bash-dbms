#!/bin/bash

table_menu(){
    while true
    do
        echo ""
        echo "Connected Database: $(basename "$CURRENT_DB")"
        echo "1) Create Table"
        echo "2) List Tables"
        echo "3) Drop Table"
        echo "4) Back to Main Menu"

        read -r -p "Choose an option: " choice

        case "$choice" in
            1)
                create_table
                ;;

            2)
                list_tables
                ;;

            3)
                drop_table
                ;;

            4)
                return
                ;;

            *)
                echo "Invalid option"
                ;;
        esac
    done
}

create_table(){
	read -r -p "Enter Table name (0 to cancel):" name
	if [[ "$name" == "0" ]]
	then 
		echo "Cancelled"
		return
	elif [[ -z "$name" ]]
	then
		echo "Name can't be empty"
	elif ! is_valid_name "$name"
	then
		echo "Invalid table name"
	elif [[ -f "$CURRENT_DB/$name.meta" ]]
	then
		echo "Table already exists"
	else
		while true
		do
			read -rp "Enter number of attributes (0 to cancel): " att
			if [[ "$att" == "0" ]]
			then 
				echo "Cancelled"
				return
			fi
			if ! [[ "$att" =~ ^0*[1-9][0-9]*$ ]]
			then 
				echo "Invalid input" 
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
				read -rp "Enter column $i name (0 to cancel): " col
				if [[ "$col" == "0" ]]
				then 
					echo "Cancelled"
					return
				elif [[ -z "$col" ]]
				then echo "Invalid input"
				elif ! is_valid_name "$col"
				then echo "Invalid column name"
				elif [[ -n "${arr[$col]}" ]]
				then
					echo "Column already used"
				else
					arr[$col]=1
					break
				fi
			done
			while true
			do
				read -rp "Enter column $i Data Type (int/string/float, 0 to cancel) : " dt
				if [[ "$dt" == "0" ]]
				then 
					echo "Cancelled"
					return
				# other datatypes??? // view types to user
				elif [[ "$dt" == "int" || "$dt" == "string" || "$dt" == "float" ]]
				then break
				else 
					echo "Invalid data type"
				fi
			done
			col_pk=false
			if [[ "$is_pk" == false ]]
			then
				read -rp "Do you want this column to be the primary key? (y = yes, anything else = no): " choice
				if [[ "$choice" == "y" || "$choice" == "Y" ]]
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
		echo "Table Created Successfully"
	fi
} 

list_tables(){
    if [[ -z "$(ls "$CURRENT_DB")" ]]
    then
        echo "No tables exist"
    else
        echo "Existing Tables:"
        ls -1 "$CURRENT_DB" | grep '\.meta$' | cut -d. -f1
    fi
}
drop_table(){
    if [[ -z "$CURRENT_DB" || ! -d "$CURRENT_DB" ]]
    then
        echo "No database connected"
        return
    fi

    read -r -p "Enter Table name (0 to cancel): " name

    if [[ "$name" == "0" ]]
    then
        echo "Cancelled"
        return
    elif [[ -z "$name" ]]
    then
        echo "Name can't be empty"
        return
    elif ! is_valid_name "$name"
    then
        echo "Invalid table name"
        return
    elif [[ ! -f "$CURRENT_DB/$name.meta" ]]
    then
        echo "Table doesn't exist"
        return
    fi

    rm "$CURRENT_DB/$name.meta" "$CURRENT_DB/$name.data"

    echo "Table dropped successfully"
}



