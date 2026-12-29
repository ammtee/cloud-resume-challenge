"""Visitor counter for my resume site.

Every page load calls this function through its Lambda function URL.
It adds 1 to the count in DynamoDB and sends the new number back.
"""
import json
import os

import boto3

TABLE_NAME = os.environ.get("TABLE_NAME", "resume-visitor-count")
COUNTER_ID = os.environ.get("COUNTER_ID", "resume")

# Created once per container, then reused on warm starts.
_table = None


def get_table():
    global _table
    if _table is None:
        _table = boto3.resource("dynamodb").Table(TABLE_NAME)
    return _table


def increment_visits(table):
    """Add 1 to the counter in a single atomic update and return the new value.

    ADD creates the attribute if it is missing, so the first visit returns 1
    and I never have to seed the table by hand.
    """
    response = table.update_item(
        Key={"id": COUNTER_ID},
        UpdateExpression="ADD visits :one",
        ExpressionAttributeValues={":one": 1},
        ReturnValues="UPDATED_NEW",
    )
    return int(response["Attributes"]["visits"])


def response(status, body):
    # CORS is handled by the function URL settings, so no CORS headers here.
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json", "Cache-Control": "no-store"},
        "body": json.dumps(body),
    }


def lambda_handler(event, context):
    method = (
        event.get("requestContext", {}).get("http", {}).get("method", "GET").upper()
    )
    if method not in ("GET", "POST"):
        return response(405, {"error": "method not allowed"})

    try:
        visits = increment_visits(get_table())
    except Exception as err:  # log it, but never show AWS errors to visitors
        print(f"ERROR updating counter: {err}")
        return response(500, {"error": "counter unavailable"})

    return response(200, {"visits": visits})
