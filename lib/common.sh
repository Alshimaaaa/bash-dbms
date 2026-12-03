#!/bin/bash
DB="$HOME/bash-dbms/databases"
mkdir -p "$DB"

is_valid_name(){
# add if empty here
if [[ $1 =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] # add reserved words, max length ??
then return 0
else return 1
fi
}

select_table(){
	CURRENT_TABLE=""
	read -r -p "Enter Table name (:q to cancel): " tab_name
	if [[ "$tab_name" == ":q" ]]
	then 
		echo "Cancelled"
		return 1
	elif [[ -z "$tab_name" ]]
	then
		echo "Name can't be empty"
		return 1
	elif [[ ! -f "$CURRENT_DB/$tab_name.meta" ]]
	then
		echo "Table doesn't exist"
		return 1
	else
		CURRENT_TABLE="$tab_name"
		return 0
	fi

}
