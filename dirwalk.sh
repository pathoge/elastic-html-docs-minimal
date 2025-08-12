#!/bin/bash

# Script to find and delete versioned directories in Elastic built-docs repository
# Deletes directories matching "x.y" pattern only if a "current" directory exists in same parent
# Includes multiple safety checks to prevent accidental deletion

set -e

echo "Elastic Documentation Version Cleanup"
echo "This script will delete version directories (x.y format) only where a 'current' directory exists"
echo

# Confirmation before proceeding
read -p "Are you sure you want to proceed with cleanup? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Operation cancelled"
    exit 0
fi

# Check if we're in the right directory
if [[ ! -d "html" ]]; then
    echo "Error: 'html' directory not found"
    echo "Please run this script from the root of the built-docs repository"
    exit 1
fi

# Safety function to validate paths before deletion
is_safe_to_delete() {
    local path_to_delete="$1"
    
    # Must be an absolute path starting with current working directory or relative path starting with html/
    local current_dir=$(pwd)
    
    # Path must start with "html/" or "raw/" and be within our current directory
    if [[ "$path_to_delete" != html/* ]] && [[ "$path_to_delete" != raw/* ]]; then
        echo "ERROR: Path '$path_to_delete' doesn't start with 'html/' or 'raw/' - refusing to delete"
        return 1
    fi
    
    # Path must be within current working directory
    local resolved_path=$(readlink -f "$path_to_delete" 2>/dev/null || echo "$path_to_delete")
    if [[ "$resolved_path" != "$current_dir"* ]]; then
        echo "ERROR: Path '$path_to_delete' is outside current directory - refusing to delete"
        return 1
    fi
    
    # Path must not be too short (avoid deleting important directories)
    if [[ ${#path_to_delete} -lt 10 ]]; then
        echo "ERROR: Path '$path_to_delete' is suspiciously short - refusing to delete"
        return 1
    fi
    
    # Path must not be a critical system directory
    if [[ "$path_to_delete" == "/" ]] || [[ "$path_to_delete" == "/usr" ]] || [[ "$path_to_delete" == "/home" ]] || [[ "$path_to_delete" == "/var" ]]; then
        echo "ERROR: Path '$path_to_delete' is a critical system directory - refusing to delete"
        return 1
    fi
    
    return 0
}

# Function to check if directory name matches version pattern (x.y)
is_version_dir() {
    local dir_name="$1"
    # Match pattern: one or more digits, dot, one or more digits
    if [[ "$dir_name" =~ ^[0-9]+\.[0-9]+$ ]]; then
        return 0
    else
        return 1
    fi
}

# Function to check if a "current" directory exists in the same parent directory
has_current_sibling() {
    local dir_path="$1"
    local parent_dir=$(dirname "$dir_path")
    
    if [[ -d "$parent_dir/current" ]]; then
        return 0
    else
        return 1
    fi
}

# Recursively walk all directories and find version directories
find_version_dirs() {
    local current_dir="$1"
    
    # Loop through all items in current directory
    for item in "$current_dir"/*; do
        # Skip if not a directory
        if [[ ! -d "$item" ]]; then
            continue
        fi
        
        # Get just the directory name (not full path)
        local dir_name=$(basename "$item")
        
        # Check if this directory matches version pattern
        if is_version_dir "$dir_name"; then
            # Check if there's a "current" directory in the same parent
            if has_current_sibling "$item"; then
                # Safety check before deletion
                if is_safe_to_delete "$item"; then
                    echo "DELETING: $item (current exists in same directory)"
                    rm -rf "$item"
                else
                    echo "SAFETY CHECK FAILED: Skipping deletion of $item"
                fi
            fi
        fi
        
        # Recursively check subdirectories
        find_version_dirs "$item"
    done
}

# Start the recursive search from the html and raw directories
echo "Scanning html directory..."
if [[ -d "html" ]]; then
    find_version_dirs "html"
fi

echo "Scanning raw directory..."
if [[ -d "raw" ]]; then
    find_version_dirs "raw"
fi

if [[ ! -d "html" ]] && [[ ! -d "raw" ]]; then
    echo "Neither html nor raw directories found"
    exit 1
fi

echo
echo "Scan completed."
