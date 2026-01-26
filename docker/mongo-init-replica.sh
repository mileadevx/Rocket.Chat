#!/bin/bash
##############################################################################
# MongoDB Replica Set Initialization Script
# This script is automatically run on first container start
##############################################################################

set -e

echo "=====> Checking MongoDB replica set status..."

# Wait for MongoDB to be ready
until mongosh --eval "db.adminCommand('ping')" > /dev/null 2>&1; do
    echo "=====> Waiting for MongoDB to start..."
    sleep 2
done

echo "=====> MongoDB is ready"

# Check if replica set is already initialized
RS_STATUS=$(mongosh --quiet --eval "try { rs.status().ok } catch(e) { 0 }")

if [ "$RS_STATUS" != "1" ]; then
    echo "=====> Initializing replica set rs0..."
    mongosh --eval "rs.initiate({_id: 'rs0', members: [{_id: 0, host: 'mongo:27017'}]})"
    echo "=====> Replica set initialized successfully"
else
    echo "=====> Replica set already initialized"
fi

# Wait for replica set to be ready
until mongosh --quiet --eval "rs.isMaster().ismaster" | grep -q "true"; do
    echo "=====> Waiting for replica set to elect primary..."
    sleep 2
done

echo "=====> Replica set is ready with primary elected"
