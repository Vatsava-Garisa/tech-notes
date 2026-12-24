**Docker is a platform that packages applications and their dependencies into lightweight, portable containers.**

- Images: Read-only templates used to create containers. (Blueprints)
- Containers: Running instances of images. Lightweight, isolated processes.
- Dockerfile: Text file with instructions to build an image.
- Registry: Storage for Docker images. (DockerHub, Private Registries)
- Volumes: Persistent data storage outside containers.
- Networks: Virtual networks for container communication.

VM: Hardware → Hypervisor → Guest OS → App Docker: Hardware → Host OS → Docker Engine → container → App

- Consistency: "Works on my machine" problem solved
- Isolation: Each container is isolated from others
- Portability: Run anywhere
- Efficiency: Lightweight compared to VMs
- Scalability: Easy to scale horizontally

--------------------------------------------------------------------------------

# Pull Images from Docker Hub

- `docker pull node:18-alpine`
- `docker pull mongo:latest`
- `docker pull nginx:alpine`

# List Local Images

- List all local docker images with details such as repository, tag, image ID, size, and creation time.

  - `docker images`

- Quiet mode - Only the image IDs.

  - `docker images -q`

- Include intermediate images

  - `docker images -a`

- Untagged images - An untagged image layer that is not referenced by any container

  - `docker images --filter "dangling=true"`

# Build an Image

- Build a docker image form the instructions in a _Dockerfile_ located in the current directory (.) and assign the resulting image a name and a tag.

  - `docker build -t my-app:1.0 .`

- Build with multiple tags.

  - `docker build -t my-app:1.0 -t my-app:latest .`

- Build using a different Dockerfile. (Dockerfile.prod)

  - `docker build -t my-app:latest -f Dockerfile.prod .`

- Build without using cache.

  - `docker build --no-cache -t my-app:1.0 .`

- Passes a build-time variable into the Dockerfile. Build arguments (ARG) are only available during the image build process. They are not available at runtime unless copied into environment variables.

  - `docker build --build-arg NODE_ENV=production -t my-app .`

# Remove Images

The image is not used by any running or stopped container. No other images depend on its layers. (unless forced)

- Removes one or more Docker images from your local system.

  - `docker rmi my-app:1.0 my-app:2.0`

- By image ID

  - docker rmi _imageID_

- Remove all images

  - `docker rmi $(docker images -q)`

- Remove dangling images

  - `docker image prune`

- Remove all unused images

  - `docker image prune -a`

- Force remove image even if containers exist or dependent layers exist.

  - `docker rmi -f my-app:1.0`

# Tag and Push Images

- Tag the local image. Creates a new tag for an existing local image so that it can be pushed to a remote registry.

  - `docker tag my-app:1.0 username/my-app:1.0`

- Push the tagged image to Docker Hub. Uploads/Pushed the locally tagged image to your Docker Hub repository with the tag 1.0.

  - `docker push username/my-app:1.0`

# Inspect Image Details

- Retrieves detailed, low-level metadata about the Docker image. It outputs as a JSON object that includes all internal details about the image.

  - `docker image inspect node:18-alpine`
  - `docker image inspect node:18-alpine --format="{{.Size}}"`

- Revels the build steps that resulted in the final image.

  - `docker history node:18-alpine`
  - `docker history --format "{{.Size}}" node:18-alpine"`

# Run a Container

- Basic run.

  - `docker run node:18-alpine`

- Run with options.

  - -d: Detached mode
  - --name: Custom container name
  - -p: Port mapping

    - `docker run -d --name my-nginx -p 8080:80 nginx`

- Run with environment variables.

  - `docker run -e NODE_ENV=prouction -e PORT=3000 my-app`

- Run with volume mount.Maps a directory from your host machine into a directory inside the container. Persists data even after the container stops.

  - `docker run -v ${pwd}/data:/app/data my-app`

- Run this container and connect it to the ocker network named _my_network_

  - `docker run --network my-network my-app`

- Run interactively.

  - -i: Keeps STDIN open so you can interact with the container.
  - -t: Allocates a TTY (terminal) insie the container, giving you a shell-like interactive environment.

    - `docker run -it ubuntu`

- Run and remove after exit.

  - `docker run --rm my-app`

# List Containers

- List all the running containers.

  - `docker ps`

- List all containers.

  - `docker ps -a`

- List all containers (quiet mode).

  - `docker ps -q`

- List only the containers that have already stopped.

  - `docker ps --filter "status=exited"`

- List all the running containers and customize the output format. Container NameContainer StatusContainer Ports

  - `docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"`

# Container Operations

- Start

  - `docker start container-name`

- Stop

  - `docker stop container-name`

- Restart

  - `docker restart container-name`

- Pause

  - `docker pause container-name`

- Unpause/Resume

  - `docker unpause container-name`

- Remove

  - `docker rm container-name`

- Force remove

  - `docker rm -f container-name`

- Remove all stopped containers

  - `docker container prune`

# Execute Commands in Running Container

- Get shell excess.

  - `docker exec -it container-name /bin/bash`
  - `docker exec -it container-name /bin/sh`

- Run single command.

  - `docker exec container-name ls -ls /app`
  - `docker exec container-name node --version`
  - `docker exec -u root container-name apt-get update`

# View Contaier Logs

- View logs.

  - `docker logs container-name`

- Follow logs.

  - `docker logs -f container-name`

- Last 100 lines.

  - `docker logs --tail 100 container-name`

- Last 30 minutes.

  - `docker logs --since 30m container-name`

- Show timestamps.

  - `docker logs -t container-name`

# Inspect Container

- Returns a complete JSON description of the container, including configuration, networking, mounts, environment, state, and runtime details.

  - `docker inspect container-name`

- Get specific fields.

  - `docker inspect --format="{{.NetworkSettings.IPAddress}}" container-name`

- Show real-time resource usage statistics of a running container.

  - CPU usage (%)
  - Memory usage/limit
  - Network I/O
  - Block I/O
  - PIDs

    - `docker stats container-name`

- Displays the list of active processes running inside a container, helping with debugging and runtime visibility.

  - The PID of each process inside the container.
  - The user running the process.
  - The start time.
  - CPU and memory usage.
  - The command being executed.

    - `docker top container-name`

# Copy Files

- From container to host.

  - `docker cp container-name:/app/logs/error.log ./`

- From host to container.

  - `docker cp ./webconfig.json container-name:/app`

# View Container Differences

- Shows all filesystem changes that happened inside a container compared to the original image it was created from.

  - A - Added
  - C - Changed
  - D - Deleted

    - `docker diff container-name`

# System Management

- `docker info`
- `docker version`
- `df -h`
- `docker system df` # Show disk usage
- `docker system prune` # Remove all unused data
- `docker system prune -a` # Remove all unused data and images
- `docker system prune --volumes` # Include volumes
- `docker stats` # All containers
- `docker stats container1 container2` # Specific containers


