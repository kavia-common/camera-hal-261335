#!/bin/bash

##########################################################################
#
# Copyright 2020 Comcast Cable Communications Management, LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# SPDX-License-Identifier: Apache-2.0
#
#########################################################################

#######################################
#
# Build Framework standard script for
#
# camera-hal component

# use -e to fail on any shell issue
# -e is the requirement from Build Framework
# set -e
set -e

# default PATHs - use `man readlink` for more info
# the path to combined build
export RDK_PROJECT_ROOT_PATH=${RDK_PROJECT_ROOT_PATH-`readlink -m ..`}
export COMBINED_ROOT=$RDK_PROJECT_ROOT_PATH

# path to build script (this script)
export RDK_SCRIPTS_PATH=${RDK_SCRIPTS_PATH-`readlink -m $0 | xargs dirname`}

# path to components sources and target
export RDK_SOURCE_PATH=${RDK_SOURCE_PATH-`readlink -m .`}
export RDK_TARGET_PATH=${RDK_TARGET_PATH-$RDK_SOURCE_PATH}

#default component name
export RDK_COMPONENT_NAME=${RDK_COMPONENT_NAME-`basename $RDK_SOURCE_PATH`}
export BUILDS_DIR=$RDK_PROJECT_ROOT_PATH
export RDK_DIR=$BUILDS_DIR
export ENABLE_RDKC_LOGGER_SUPPORT=true


export PLATFORM_SDK=${RDK_TOOLCHAIN_PATH}
export FSROOT=$RDK_FSROOT_PATH
export FSROOT_PATH=$RDK_FSROOT_PATH
#cross compiler
export CC=${SOURCETOOLCHAIN}gcc
export CXX=${SOURCETOOLCHAIN}g++
export STRIP=${RDK_TOOLCHAIN_PATH}/arm-linux-gnueabihf/bin/arm-linux-gnueabihf-strip

if [ "$XCAM_MODEL" == "SCHC2" ] || [ "$XCAM_MODEL" == "XHB1" ] || [ "$XCAM_MODEL" == "XHC3" ]; then
    echo "Enable xStreamer by default for xCam2 and DBC"
    export ENABLE_XSTREAMER=true
else
    echo "Disable xStreamer by default for xCam and iCam2"
    export ENABLE_XSTREAMER=false
fi

# parse arguments
INITIAL_ARGS=$@

function usage()
{
    set +x
    echo "Usage: `basename $0` [-h|--help] [-v|--verbose] [action]"
    echo "    -h    --help                  : this help"
    echo "    -v    --verbose               : verbose output"
    echo "    -p    --platform  =PLATFORM   : specify platform for rdklogger"
    echo
    echo "Supported actions:"
    echo "      configure, clean, build (DEFAULT), rebuild, install"
}

# options may be followed by one colon to indicate they have a required argument
if ! GETOPT=$(getopt -n "build.sh" -o hvp: -l help,verbose,platform: -- "$@")
then
    usage
    exit 1
fi

eval set -- "$GETOPT"

while true; do
  case "$1" in
    -h | --help ) usage; exit 0 ;;
    -v | --verbose ) set -x ;;
    -p | --platform ) CC_PLATFORM="$2" ; shift ;;
    -- ) shift; break;;
    * ) break;;
  esac
  shift
done

ARGS=$@


# component-specific vars
export FSROOT=${RDK_FSROOT_PATH}

if [ "$XCAM_MODEL" == "SCHC2" ]; then
    echo "Setting environmental variables and Pre rule makefile for xCam2"
. ${RDK_PROJECT_ROOT_PATH}/build/components/amba/sdk/setenv2
export PLATFORM=S3L
elif [ "$XCAM_MODEL" == "SERXW3" ] || [ "$XCAM_MODEL" == "SERICAM2" ] || [ "$XCAM_MODEL" == "XHB1" ] || [ "$XCAM_MODEL" == "XHC3" ]; then
    echo "Setting environmental variables and Pre rule makefile for xCam/iCam2"
. ${RDK_PROJECT_ROOT_PATH}/build/components/sdk/setenv2
else #No Matching platform
    echo "Source environment that include packages for your platform. The environment variables PROJ_PRERULE_MAK_FILE should refer to the platform s PreRule make"
fi

#PROJ_ROOT=${RDK_PROJECT_ROOT_PATH}/sdk/fsroot/src/
#. ${RDK_PROJECT_ROOT_PATH}/build/components/amba/sdk/setenv

export SYSAPPS_PATH=${RDK_PROJECT_ROOT_PATH}/sysapps

# functional modules

function configure()
{
    cd $RDK_SOURCE_PATH
    cmake . -DRDK_PROJECT_ROOT_PATH=${RDK_PROJECT_ROOT_PATH} -DSOC_VERSION=arch_s3l -DARCH=armv7-a-hf -DINCLUDE_DIR_PATH=${RDK_FSROOT_PATH}/usr/include -DLIB_PATH=${RDK_FSROOT_PATH}/usr/lib -DSTRIP=${STRIP} -DPLATFORM_BREAKPAD_BINARY=${PLATFORM_BREAKPAD_BINARY} -DPLATFORM_SYMBOL_PATH=${PLATFORM_SYMBOL_PATH} -DCMAKE_C_COMPILER=${RDK_TOOLCHAIN_PATH}/bin/arm-linux-gnueabihf-gcc -DCMAKE_CXX_COMPILER=${RDK_TOOLCHAIN_PATH}/bin/arm-linux-gnueabihf-g++

    true
}

function clean()
{
    cd $RDK_SOURCE_PATH/streamer/soc
    make clean

    cd $RDK_SOURCE_PATH/streamer/xBroker/xProducer
    make clean

    cd $RDK_SOURCE_PATH/streamer/xBroker/xConsumer
    make clean

    if [ "$XCAM_MODEL" == "XHB1" ]; then
        cd $RDK_SOURCE_PATH/sensor/soc/
        make clean

        cd $RDK_SOURCE_PATH/battery/soc/
        make clean

        cd $RDK_SOURCE_PATH/led/soc
        make clean

    elif [ "$XCAM_MODEL" == "XHC3" ]; then
        cd $RDK_SOURCE_PATH/sensor/soc/
        make clean

        cd $RDK_SOURCE_PATH/led/soc
        make clean
    fi
    
    if [ "$XCAM_MODEL" == "XHB1" ]; then
        cd $RDK_SOURCE_PATH/streamer/soc/smartrc/src_1.0
        make clean    
        cd -
        cd $RDK_SOURCE_PATH/streamer/soc/smartrc/src_2.0
        make clean

    else
	
   	 if [ $ENABLE_XSTREAMER == 'true' ]; then 
        	if [ -d "$RDK_SOURCE_PATH/streamer/soc/smartrc" ]; then
            		echo "SmartRC is enabled in $XCAM_MODEL, Cleaning smartrc directory"
            		cd $RDK_SOURCE_PATH/streamer/soc/smartrc
            		make clean
		fi
        fi
    fi

    cd $RDK_SOURCE_PATH/streamer/xaudio
    make clean

    cd $RDK_SOURCE_PATH/streamer/xBroker/xConsumer/sample
    make clean
}

function build()
{
    echo PROJ_ROOT=$PROJ_ROOT
    echo TOP_DIR=$TOP_DIR
    echo PROJ_BIN=$PROJ_BIN
    echo PROJ_IMG=$PROJ_IMG
    echo PROJ_INSTALL=$PROJ_INSTALL
    echo SOURCETOOLCHAINDIR=$SOURCETOOLCHAINDIR
    echo SOURCETOOLCHAIN=$SOURCETOOLCHAIN
    echo PROJ_PRERULE_MAK_FILE=$PROJ_PRERULE_MAK_FILE
    echo ROOT_FS=$ROOT_FS
    echo -n "!!!!!! Start....... !!!!!!"
    echo

    set -e

    cd $RDK_SOURCE_PATH
    make

    cd $RDK_SOURCE_PATH/streamer/soc
    cmake --build . --target install_symbols

    #Building audio module
    cd $RDK_SOURCE_PATH/streamer/xaudio
    cmake --build . --target install_symbols

    if [ "$XCAM_MODEL" == "XHB1" ]; then
        cd $RDK_SOURCE_PATH/sensor/soc
        make
        install

        cd $RDK_SOURCE_PATH/battery/soc
        make
        install

        #Building led module
        cd $RDK_SOURCE_PATH/led/soc
        make
        install
    elif [ "$XCAM_MODEL" == "XHC3" ]; then
        cd $RDK_SOURCE_PATH/sensor/soc
        make
        install

        #Building led module
        cd $RDK_SOURCE_PATH/led/soc
        make
        install
    fi
 echo "Building smartrc v1.0 for $XCAM_MODEL"

    if [ "$XCAM_MODEL" == "XHB1" ]; then
	echo "Building smartrc v1.0 for $XCAM_MODEL"

    	cd $RDK_SOURCE_PATH/streamer/soc/smartrc/src_1.0
        make
        install
	cd -
	echo "Building smartrc v2.0 for $XCAM_MODEL"
	cd $RDK_SOURCE_PATH/streamer/soc/smartrc/src_2.0
	make    
        install 
    else
    
    	if [ $ENABLE_XSTREAMER == 'true' ]; then
        	echo "SmartRC is enabled in $XCAM_MODEL, Make smartrc binary"
        	cd $RDK_SOURCE_PATH/streamer/soc/smartrc
        	make
                cmake --build . --target install_symbols
                install
    	fi
    fi

    #Buildind xStreamer module
    cd $RDK_SOURCE_PATH/streamer/xBroker/xProducer/
    cmake --build . --target install_symbols

    #Building (consumer)
    cd $RDK_SOURCE_PATH/streamer/xBroker/xConsumer/
    cmake --build . --target install_symbols

    cd $RDK_SOURCE_PATH
    install

    echo " xStreamer installed succesfully"
    return
}

function rebuild()
{
    clean
    build
}

function install()
{
    echo "Start Streamerhal Installation"

    cd $RDK_SOURCE_PATH

    if [ ! -d ${FSROOT_PATH}/usr/include/streamer ]; then
        mkdir -p ${FSROOT_PATH}/usr/include/streamer
    fi

    if [ -f "streamer/xBroker/xStreamerAgent.h" ]; then
       cp streamer/xBroker/xStreamerAgent.h $FSROOT_PATH/usr/include/streamer
    fi

    if [ -f "streamer/stream_hal_api.h" ]; then
       cp streamer/stream_hal_api.h $FSROOT_PATH/usr/include/streamer
    fi

    if [ -f "streamer/xBroker/xProducer/include/xStreamerProducer.h" ]; then
       cp streamer/xBroker/xProducer/include/xStreamerProducer.h $FSROOT_PATH/usr/include/streamer
    fi

    if [ -f "streamer/xBroker/xConsumer/xStreamerConsumer.h" ]; then
       cp streamer/xBroker/xConsumer/xStreamerConsumer.h $FSROOT_PATH/usr/include/streamer
    fi

    if [ -f "streamer/xaudio/xaudioapi.h" ]; then
       cp streamer/xaudio/xaudioapi.h $FSROOT_PATH/usr/include/streamer
    fi

    if [ -f "streamer/soc/bin/libstreamerhal.so" ]; then
       cp -R streamer/soc/bin/libstreamerhal.so.0.0 $PROJ_INSTALL/usr/lib
       ln -sf libstreamerhal.so.0.0 $PROJ_INSTALL/usr/lib/libstreamerhal.so
    fi

    if [ -f "streamer/soc/bin/libstreamerhal.so" ]; then
       cp -R streamer/soc/bin/libstreamerhal.so $FSROOT_PATH/usr/lib
    fi

    if [ -f "streamer/xaudio/libxaudioapi.so" ]; then
       cp -R streamer/xaudio/libxaudioapi.so ${PROJ_ROOT}/vendor/img/fs/shadow_root/usr/lib/
    fi

    if [ -f "streamer/xBroker/xProducer/lib/libstreamerproducer.so" ]; then
       cp -rf streamer/xBroker/xProducer/lib/libstreamerproducer.so* ${PROJ_ROOT}/vendor/img/fs/shadow_root/usr/lib/
    fi

    if [ -f "streamer/xBroker/xConsumer/lib/libstreamerconsumer.so" ]; then
       cp -rf streamer/xBroker/xConsumer/lib/libstreamerconsumer.so* ${PROJ_ROOT}/vendor/img/fs/shadow_root/usr/lib/
    fi

    if [ -f "streamer/xBroker/xConsumer/sample/xstream_test" ]; then
       cp -rf streamer/xBroker/xConsumer/sample/xstream_test ${PROJ_ROOT}/vendor/img/fs/shadow_root/usr/local/bin
    fi

    if [ -f "streamer/soc/img/xfinity_logo.bmp" ]; then
        cp -R streamer/soc/img/xfinity_logo.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/xfinity_logo_1080p.bmp" ]; then
        cp -R streamer/soc/img/xfinity_logo_1080p.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/xfinity_logo_360p.bmp" ]; then
        cp -R streamer/soc/img/xfinity_logo_360p.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/cox.bmp" ]; then
        cp -R streamer/soc/img/cox.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/helix_logo.bmp" ]; then
	cp -R streamer/soc/img/helix_logo.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/helix_logo_1080p.bmp" ]; then
        cp -R streamer/soc/img/helix_logo_1080p.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/helix_logo_360p.bmp" ]; then
        cp -R streamer/soc/img/helix_logo_360p.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/rogers_logo.bmp" ]; then
        cp -R streamer/soc/img/rogers_logo.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/rogers_logo_1080p.bmp" ]; then
        cp -R streamer/soc/img/rogers_logo_1080p.bmp $FSROOT_PATH/etc
    fi

    if [ -f "streamer/soc/img/rogers_logo_360p.bmp" ]; then
        cp -R streamer/soc/img/rogers_logo_360p.bmp $FSROOT_PATH/etc
    fi


    if [ "$XCAM_MODEL" == "XHB1" ] || [ "$XCAM_MODEL" == "XHC3" ]; then
        if  [ -f "led/soc/libledhal.so" ]; then
            cp -rf led/soc/libledhal.so* ${PROJ_ROOT}/vendor/img/fs/shadow_root/usr/lib/
        fi
    fi

    if [ "$XCAM_MODEL" == "XHB1" ]; then
		if  [ -f "streamer/soc/smartrc/src_1.0/smartrc_v1" ]; then
			echo "Installing smartrc binary for $XCAM_MODEL"
        		cp -R streamer/soc/smartrc/src_1.0/smartrc_v1 $FSROOT_PATH/usr/bin
		fi
		if  [ -f "streamer/soc/smartrc/src_2.0/smartrc" ]; then
			 echo "Installing smartrc binary for $XCAM_MODEL"
		 	cp -R streamer/soc/smartrc/src_2.0/smartrc $FSROOT_PATH/usr/bin
		fi
    else	
    	# For xstreamer copy smartrc
    	if [ $ENABLE_XSTREAMER == 'true' ]; then
        	if  [ -f "streamer/soc/smartrc/smartrc" ]; then
            		echo "Installing smartrc binary for $XCAM_MODEL"
            		cp -R streamer/soc/smartrc/smartrc $FSROOT_PATH/usr/bin
        	fi
    	else
        	echo "XSTREAMER is disabled in the build, hence skip copying smartrc binary to final image, instead it gets copied from plugins repo"
    	fi
    fi
}

function setHydra()
{
    echo "setHydra - Disable xStreamer"
    export ENABLE_XSTREAMER=false
}

# run the logic

#these args are what left untouched after parse_args
HIT=false

for i in "$ARGS"; do
    case $i in
        enableHydra)  HIT=true; setHydra ;;
        configure)  HIT=true; configure ;;
        clean)      HIT=true; clean ;;
        build)      HIT=true; build ;;
        rebuild)    HIT=true; rebuild ;;
        install)    HIT=true; install ;;
        *)
            #skip unknown
        ;;
    esac
done

# if not HIT do build by default
if ! $HIT; then
  build
fi
