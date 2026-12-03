// Taskboard delivery pipeline.
// Every branch and pull request runs stages 1-6; only main deploys (stage 7).
// Any failing stage stops the pipeline, so nothing broken or insecure reaches the cluster.
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '15'))
        timeout(time: 45, unit: 'MINUTES')
    }

    environment {
        AWS_REGION = 'ap-southeast-2'
        APP        = 'taskboard'
        NAMESPACE  = 'taskboard'
    }

    stages {
        stage('1. Checkout') {
            steps {
                checkout scm
                script {
                    def sha     = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                    def branch  = env.BRANCH_NAME.replaceAll('[^A-Za-z0-9_.-]', '-')
                    def account = sh(script: 'aws sts get-caller-identity --query Account --output text', returnStdout: true).trim()
                    env.IMAGE_TAG = "${branch}-${env.BUILD_NUMBER}-${sha}"      // unique, traceable tag
                    env.REGISTRY  = "${account}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
                    env.IMAGE     = "${env.REGISTRY}/${env.APP}:${env.IMAGE_TAG}"
                    env.ARTIFACTS = "capstone-artifacts-${account}"
                }
                echo "Image for this build: ${env.IMAGE}"
            }
        }

        stage('2. Maven build and test') {
            steps {
                sh 'mvn -B clean verify'          // compiles, runs the JUnit tests, writes the JaCoCo coverage report
            }
            post {
                always { junit 'target/surefire-reports/*.xml' }
                success { archiveArtifacts artifacts: 'target/*.jar', fingerprint: true }
            }
        }

        stage('3. SonarQube analysis') {
            steps {
                withSonarQubeEnv('sonarqube') {
                    sh 'mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:sonar -Dsonar.projectKey=taskboard -Dsonar.projectName=taskboard'
                }
            }
        }

        stage('3b. Quality gate') {
            steps {
                // SonarQube reports the gate result back through its webhook; a failed gate stops the pipeline here
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('4. Docker build') {
            steps {
                sh 'docker build -t "$IMAGE" .'
            }
        }

        stage('5. Trivy scan') {
            steps {
                // Full report of HIGH and CRITICAL findings, kept with the build and in S3
                sh '''
                    trivy image --no-progress --scanners vuln --severity HIGH,CRITICAL --format table -o trivy-report.txt "$IMAGE"
                    trivy config --severity HIGH,CRITICAL --format table -o trivy-config-report.txt .
                '''
                // Gate: fail on any CRITICAL vulnerability that has a fix available,
                // except documented, expiring exceptions in .trivyignore.yaml (each with its reason)
                sh 'trivy image --no-progress --scanners vuln --severity CRITICAL --ignore-unfixed --ignorefile .trivyignore.yaml --exit-code 1 "$IMAGE"'
            }
            post {
                always {
                    archiveArtifacts artifacts: 'trivy-*.txt', allowEmptyArchive: true
                    sh 'aws s3 cp trivy-report.txt "s3://$ARTIFACTS/trivy/$IMAGE_TAG.txt" --only-show-errors || true'
                }
            }
        }

        stage('6. Push to ECR') {
            steps {
                // Logs in with the EC2 instance role: no access keys exist anywhere
                sh '''
                    aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY"
                    docker push "$IMAGE"
                    docker logout "$REGISTRY"
                '''
            }
        }

        stage('7. Deploy to k3s') {
            when { branch 'main' }
            steps {
                withCredentials([file(credentialsId: 'kubeconfig-taskboard', variable: 'KUBECONFIG')]) {
                    sh '''
                        # Image pull secret from a fresh ECR token (tokens expire after 12 hours, so it is renewed on every deploy)
                        kubectl -n "$NAMESPACE" create secret docker-registry ecr-pull \
                          --docker-server="$REGISTRY" --docker-username=AWS \
                          --docker-password="$(aws ecr get-login-password --region "$AWS_REGION")" \
                          --dry-run=client -o yaml | kubectl apply -f -

                        # Fill in image and version, then apply (the namespace itself is created by Ansible)
                        rm -rf rendered && mkdir rendered
                        for f in k8s/*.yaml; do
                          case "$f" in k8s/00-namespace.yaml) continue;; esac
                          sed -e "s|__IMAGE__|$IMAGE|g" -e "s|__VERSION__|$IMAGE_TAG|g" "$f" > "rendered/$(basename "$f")"
                        done
                        kubectl apply -f rendered/

                        kubectl -n "$NAMESPACE" annotate deployment/"$APP" \
                          kubernetes.io/change-cause="Jenkins build $BUILD_NUMBER: $IMAGE_TAG" --overwrite

                        # Wait until the new pods are ready (readiness probe) or fail after 5 minutes
                        kubectl -n "$NAMESPACE" rollout status deployment/"$APP" --timeout=300s
                        kubectl -n "$NAMESPACE" get pods -l app="$APP" -o wide
                    '''
                }
            }
            post {
                failure {
                    // A failed rollout is undone automatically, so the previous version keeps serving
                    withCredentials([file(credentialsId: 'kubeconfig-taskboard', variable: 'KUBECONFIG')]) {
                        sh 'kubectl -n "$NAMESPACE" rollout undo deployment/"$APP" || true'
                    }
                }
            }
        }
    }

    post {
        success { echo "Pipeline passed for ${env.IMAGE}" }
        failure { echo 'Pipeline failed: open the red stage to see why' }
        always {
            sh 'docker image rm "$IMAGE" >/dev/null 2>&1 || true'
            cleanWs()
        }
    }
}
