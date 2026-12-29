import os
import json
import boto3
from botocore.exceptions import ClientError

SNS_TOPIC_ARN = os.environ.get("SNS_TOPIC_ARN", "")
DRY_RUN = os.environ.get("DRY_RUN", "true").lower() == "true"

ec2 = boto3.client("ec2")
sns = boto3.client("sns")


def find_unattached_volumes():
    """Encuentra volúmenes EBS en estado 'available' (sin adjuntar a ninguna instancia)."""
    response = ec2.describe_volumes(
        Filters=[{"Name": "status", "Values": ["available"]}]
    )
    return [
        {
            "VolumeId": vol["VolumeId"],
            "SizeGiB": vol["Size"],
            "VolumeType": vol["VolumeType"],
            "AZ": vol["AvailabilityZone"],
        }
        for vol in response.get("Volumes", [])
    ]


def find_idle_elastic_ips():
    """Encuentra Elastic IPs que no están asociadas a ninguna instancia o interfaz de red."""
    response = ec2.describe_addresses()
    return [
        {
            "AllocationId": addr.get("AllocationId"),
            "PublicIp": addr.get("PublicIp"),
        }
        for addr in response.get("Addresses", [])
        if "AssociationId" not in addr
    ]


def find_running_instances():
    """Lista instancias EC2 encendidas para auditoría de costos fuera de horario."""
    response = ec2.describe_instances(
        Filters=[{"Name": "instance-state-name", "Values": ["running"]}]
    )
    instances = []
    for reservation in response.get("Reservations", []):
        for inst in reservation.get("Instances", []):
            name = next(
                (t["Value"] for t in inst.get("Tags", []) if t["Key"] == "Name"),
                "Sin nombre",
            )
            instances.append(
                {
                    "InstanceId": inst["InstanceId"],
                    "Name": name,
                    "InstanceType": inst["InstanceType"],
                }
            )
    return instances


def lambda_handler(event, context):
    unattached_volumes = find_unattached_volumes()
    idle_eips = find_idle_elastic_ips()
    running_instances = find_running_instances()

    report = {
        "dry_run": DRY_RUN,
        "summary": {
            "unattached_ebs_volumes": len(unattached_volumes),
            "idle_elastic_ips": len(idle_eips),
            "running_ec2_instances": len(running_instances),
        },
        "details": {
            "unattached_ebs_volumes": unattached_volumes,
            "idle_elastic_ips": idle_eips,
            "running_ec2_instances": running_instances,
        },
    }

    message = json.dumps(report, indent=2)
    print("FinOps Report:\n", message)

    if SNS_TOPIC_ARN:
        try:
            sns.publish(
                TopicArn=SNS_TOPIC_ARN,
                Subject="[FinOps] Reporte Diario de Recursos AWS",
                Message=message,
            )
        except ClientError as exc:
            print(f"Error al publicar en SNS: {exc}")

    return {"statusCode": 200, "body": message}