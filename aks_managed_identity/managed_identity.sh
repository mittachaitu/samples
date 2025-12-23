#!/bin/bash
set -x

MANAGED_IDENTITY_NAME="manifold-blob-access"
MY_RESOURCE_GROUP="<YOUR_RESOURCE_GROUP_NAME>"
STORAGE_ACCOUNT_NAME="<YOUR_STORAGE_ACCOUNT_NAME>"
AKS_CLUSTER_NAME="<AKS_CLUSTER_NAME>"
SERVICE_ACCOUNT_NAMESPACE="default"
SERVICE_ACCOUNT_NAME="identity-sa"
FEDERATED_IDENTITY_CREDENTIAL_NAME="federated-credential-mittas"


# Create a user-assigned managed identity
az identity create --name ${MANAGED_IDENTITY_NAME} --resource-group ${MY_RESOURCE_GROUP}

# Get the clientID of managed identity
CLIENT_ID=$(az identity show --name ${MANAGED_IDENTITY_NAME} --resource-group ${MY_RESOURCE_GROUP} --query clientId --output tsv)

# Assign the relevent role to the managed identity for the storage account
az role assignment create --assignee ${CLIENT_ID} --role "Storage Blob Data Reader" --scope $(az storage account show --name ${STORAGE_ACCOUNT_NAME} --resource-group ${MY_RESOURCE_GROUP} --query id --output tsv)

# Enable the Workload Identity and OIDC issuer on the AKS cluster
az aks update --name ${AKS_CLUSTER_NAME} --resource-group ${MY_RESOURCE_GROUP} --enable-oidc-issuer --enable-workload-identity

# Get the OIDC issuer URL
OIDC_ISSUER_URL=$(az aks show --name ${AKS_CLUSTER_NAME} --resource-group ${MY_RESOURCE_GROUP} --query "oidcIssuerProfile.issuerUrl" --output tsv)

# Create serviceaccount in the application namespace
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceAccount
metadata:
  annotations:
    azure.workload.identity/client-id: ${CLIENT_ID}
  name: ${SERVICE_ACCOUNT_NAME}
  namespace: ${SERVICE_ACCOUNT_NAMESPACE}
EOF

# Create a federated identity credential for the managed identity
az identity federated-credential create --name ${FEDERATED_IDENTITY_CREDENTIAL_NAME} --identity-name ${MANAGED_IDENTITY_NAME} --resource-group ${MY_RESOURCE_GROUP} --issuer ${OIDC_ISSUER_URL} --subject system:serviceaccount:${SERVICE_ACCOUNT_NAMESPACE}:${SERVICE_ACCOUNT_NAME}
