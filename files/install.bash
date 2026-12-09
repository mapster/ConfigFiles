#!/bin/bash

SOURCE="${BASH_SOURCE[0]}"
while [ -h "$SOURCE" ]; do # resolve $SOURCE until the file is no longer a symlink
  DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"
  SOURCE="$(readlink "$SOURCE")"
  [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE" # if $SOURCE was a relative symlink, we need to resolve it relative to the path where the symlink file was located
done
DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"
cd "$DIR" || exit 1

printf '\033[00m'

#text modifications
GREEN=$'\033[1;32m'
LGREEN=$'\033[0;32m'
RED=$'\033[1;31m'
YEL=$'\033[0;33m'
CYAN=$'\033[0;36m'
CLEAN=$'\033[00m'

paths="../paths"
files="."
toInstall=""

doUninst=false
doCopy=false
doAll=false
doLink=false
doFix=false

printHelp(){
    echo "Install config files from $files to their specified paths from $files"
    echo "(Symbolic links to the files in the repo is the default action)"
    echo ""
    echo "Usage: $0 <action> [--all|-a] [--force|-f | --fix] [file1 [file2 ..]]"
    echo "Use link --fix to repair existing symlinks with the wrong target."
    echo ""
    echo "Available actions:"
    printf "  %-12s    :  %s\n" "copy, c" "make hard copies of the file(s)"
    printf "  %-12s    :  %s\n" "help, h" "print this fine help text"
    printf "  %-12s    :  %s\n" "link, l" "install files as links"
    printf "  %-12s    :  %s\n" "list" "list available config files"
    printf "  %-12s    :  %s\n" "uninstall, u" "remove files/links"
    echo ""
}

linkPointsTo(){
    local target
    target=$(readlink -f "$1") && [ "$target" = "$2" ]
}

listFiles(){
    for i in `ls "$files"`
    do
        state=""
        instPath="`cat $paths/$i.path`"
        instPath="`eval echo $instPath`"
        if [ -h "$instPath" ]; then
            if linkPointsTo "$instPath" "$(readlink -f "$files/$i")"; then
                state="$GREEN Installed $CYAN(linked)$CLEAN"
            else
                state="$RED Not installed $CYAN(wrong link)$CLEAN"
            fi
        elif [ -e "$instPath" ]; then
            if [ -z "`diff "$instPath" "$files/$i"`" ]; then
                state="$GREEN Installed $YEL(hard-copy)$CLEAN"
            else
                state="$RED Old version $LGREEN(exists)$CLEAN"
            fi
        else
            state="$RED Not installed$CLEAN"
        fi
        printf "%-50s :   " "$i" 
        printf '%s\n' "$state"
    done
}

verifyDir(){
    toDir=`dirname "$instPath"`
    if [ ! -d "$toDir" ]; then
        msg=`mkdir -pv "$toDir"`
        echo "$msg"
    fi
}


if [ $# -eq 0 ]; then
    listFiles
    exit
fi

#check action
case $1 in
    link|l)
        doLink=true
        ;;
    uninstall|u)
        doUninst=true
        ;;
    copy|c)
        doCopy=true
        ;;
    list)
        listFiles
        exit
        ;;
    help|h)
        printHelp
        exit
        ;;
    *)
        echo "Invalid action: $1"
        echo "-----"
        printHelp
        exit
        ;;
esac
shift

#fetch file arguments to perform on
for i in $*
do
    case $i in
        --all|-a)
            doAll=true
            ;;
        --force|-f)
            doUninst=true
            ;;
        --fix)
            doFix=true
            ;;
        *)
            if [ -f "$files/$i" -o -d "$files/$i" ]; then
                toInstall="$toInstall $i"
            else
                echo "$i: No such config file."
                exit
            fi
            ;;
    esac
done

if $doFix && { ! $doLink || $doUninst; }; then
    echo "--fix requires the link action and cannot be combined with --force." >&2
    exit 1
fi

# if --all is given then add all files to toInstall
if $doAll; then
    toInstall=""
    for i in `ls $files`
    do
        toInstall="$toInstall $i"
    done
fi

# iterate over files and perform actions
fixStatus=0
for i in $toInstall
do
    instPath="`cat $paths/$i.path`"
    instPath="`eval echo $instPath`"

    if $doFix; then
        if [ ! -h "$instPath" ]; then
            continue
        fi
        if ! abs=$(readlink -f "$files/$i"); then
            echo "Cannot resolve config source: $files/$i" >&2
            fixStatus=1
        elif ! linkPointsTo "$instPath" "$abs"; then
            ln -sfnv "$abs" "$instPath" || fixStatus=1
        fi
        continue
    fi

    #Uninstalling if specified
    if [ $doUninst -a -e $instPath ] ; then
        msg=`rm -rv "$instPath" 2>&1`
        echo "Removing $i: $msg"
    fi

    #Checking if file already exists

    if [ $doCopy -a -e $instPath ]; then 
        echo "Error - $i: $instPath already exists."
        exit

        #Copying
    elif $doCopy; then
        verifyDir
        msg=`cp -rv "$files/$i" "$instPath"`
        echo "Copying $i: $msg"

        #Linking
    elif $doLink; then
        verifyDir
        PWD=`pwd`
        abs="`readlink -fn "$PWD/$files/$i"`"
        msg=`ln -vs "$abs" "$instPath"`
        echo "Linking $i: $msg"
    fi
done

if $doFix; then
    exit "$fixStatus"
fi

