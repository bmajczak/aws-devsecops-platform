pipeline {
    agent any

    options {
        disableConcurrentBuilds()
    }

    environment {
        AWS_CLI_AUTO_PROMPT = 'off'
        AWS_PAGER = ''
        AWS_REGION = 'eu-central-1'
        ECR_REGISTRY = '332428815411.dkr.ecr.eu-central-1.amazonaws.com'
        ECR_REPOSITORY = 'devsecops/webapp'
        EKS_CLUSTER = 'eks_cluster'
        K8S_NAMESPACE = 'devsecops'
        HELM_RELEASE = 'app'
        HELM_CHART = './helm/webapp'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Validate Helm chart') {
            steps {
                sh '''
                    helm lint "$HELM_CHART" --strict --set-string image.tag="$BUILD_NUMBER"
                '''
            }
        }

        stage('Build image') {
            steps {
                sh '''
                    docker build \
                      -t ${ECR_REGISTRY}/${ECR_REPOSITORY}:${BUILD_NUMBER} .
                '''
            }
        }

        stage('Login to ECR') {
            steps {
                sh '''
                    aws ecr get-login-password \
                      --region ${AWS_REGION} \
                    | docker login \
                      --username AWS \
                      --password-stdin \
                      ${ECR_REGISTRY}
                '''
            }
        }

        stage('Push image') {
            steps {
                sh '''
                    docker push \
                      ${ECR_REGISTRY}/${ECR_REPOSITORY}:${BUILD_NUMBER}
                '''
            }
        }

        stage('Configure EKS access') {
            steps {
                script {
                    env.KUBECONFIG = "${pwd(tmp: true)}/eks-${env.BUILD_NUMBER}.yaml"
                }
                sh '''
                    umask 077
                    aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER" --kubeconfig "$KUBECONFIG"
                '''
            }
        }

        stage('Deploy with Helm') {
            steps {
                sh '''
                    kubectl get secret db-secret -n "$K8S_NAMESPACE" -o 'go-template={{if .data.connectionString}}present{{end}}' | grep -qx present || {
                        echo "Cannot verify db-secret.connectionString in $K8S_NAMESPACE" >&2
                        exit 1
                    }

                    helm upgrade --install "$HELM_RELEASE" "$HELM_CHART" \
                      --namespace "$K8S_NAMESPACE" \
                      --set-string image.repository="$ECR_REGISTRY/$ECR_REPOSITORY" \
                      --set-string image.tag="$BUILD_NUMBER" \
                      --wait --rollback-on-failure --timeout 120s
                '''
            }
        }
    }

    post {
        always {
            script {
                if (env.KUBECONFIG == "${pwd(tmp: true)}/eks-${env.BUILD_NUMBER}.yaml") {
                    sh 'rm -f -- "$KUBECONFIG"'
                }
            }
        }
    }
}
