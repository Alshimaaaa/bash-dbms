#!/bin/bash

table_menu(){
    while true
    do
        echo ""
        echo "Connected Database: $(basename "$CURRENT_DB")"
        echo "1) Create Table"
        echo "2) List Tables"
        echo "3) Drop Table"
        echo "4) Insert into Table"
        echo "5) Select From Table"
        echo "6) Delete From Table"
        echo "7) Update Table"
        echo "8) Back to Main Menu"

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
                insert_into_table
                ;;
            5)
                select_from_table
                ;;
            6)
                delete_from_table
                ;; 
            7)
                echo "Update Table selected"
                ;;                              
            8)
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
				read -rp "Enter column $i Data Type (int/string, 0 to cancel) : " dt
				if [[ "$dt" == "0" ]]
				then 
					echo "Cancelled"
					return
				
				elif [[ "$dt" == "int" || "$dt" == "string" ]]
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
			elif [[ -z "$input" ]]
			then
				echo "Value can't be empty"
				continue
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
