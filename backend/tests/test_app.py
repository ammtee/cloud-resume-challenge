import json
import os
import sys

import boto3
import pytest
from moto import mock_aws

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "visitor_counter"))
os.environ.setdefault("AWS_DEFAULT_REGION", "me-south-1")
os.environ["TABLE_NAME"] = "test-visitor-count"

import app  # noqa: E402


@pytest.fixture
def table():
    with mock_aws():
        ddb = boto3.resource("dynamodb", region_name="me-south-1")
        t = ddb.create_table(
            TableName="test-visitor-count",
            KeySchema=[{"AttributeName": "id", "KeyType": "HASH"}],
            AttributeDefinitions=[{"AttributeName": "id", "AttributeType": "S"}],
            BillingMode="PAY_PER_REQUEST",
        )
        app._table = t
        yield t
        app._table = None


def call(method="GET"):
    return app.lambda_handler({"requestContext": {"http": {"method": method}}}, None)


def test_first_visit_starts_at_one(table):
    res = call()
    assert res["statusCode"] == 200
    assert json.loads(res["body"]) == {"visits": 1}


def test_each_visit_adds_one(table):
    for _ in range(4):
        res = call()
    assert json.loads(res["body"])["visits"] == 4
    item = table.get_item(Key={"id": "resume"})["Item"]
    assert int(item["visits"]) == 4


def test_other_methods_are_rejected(table):
    res = call("DELETE")
    assert res["statusCode"] == 405


def test_dynamodb_error_returns_500_without_details(table):
    class BrokenTable:
        def update_item(self, **kwargs):
            raise RuntimeError("AccessDenied: secret details")

    app._table = BrokenTable()
    res = call()
    assert res["statusCode"] == 500
    assert "secret" not in res["body"]
